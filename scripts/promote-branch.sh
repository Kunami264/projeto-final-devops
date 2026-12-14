#!/usr/bin/env bash
# Promove um commit já validado para o ramo seguinte (dev → stg, stg → main) e arranca o pipeline desse ramo.
# Só é usado pelo pipeline. O arranque é explícito porque um push feito com o GITHUB_TOKEN não desencadeia
# outros workflows (regra do GitHub, para evitar ciclos).
#
# Uso: promote-branch.sh <origem> <destino> <commit> <workflow>...
#   stg   aceita um merge (tem os seus próprios commits de merge)
#   main  só avança em linha reta: fica exatamente no commit validado em STG, o mesmo da imagem
set -euo pipefail

SOURCE=${1:?Usage: promote-branch.sh <source> <target> <commit> <workflow>...}
TARGET=${2:?missing target branch}
COMMIT=${3:?missing commit}
shift 3
WAIT=${WAIT:-5}

push() {
    git push origin "$1:refs/heads/$TARGET" || {
        echo "::error::Push to $TARGET was refused. If this commit changes .github/workflows, GitHub may require a manual push: git push origin $TARGET"
        exit 1
    }
}

# Numa função: o checkout do ramo de destino troca este ficheiro a meio da execução
main() {
    git fetch --quiet origin "+refs/heads/$TARGET:refs/remotes/origin/$TARGET"

    if git merge-base --is-ancestor "$COMMIT" "origin/$TARGET"; then
        echo "$TARGET already contains ${COMMIT:0:7}: nothing to merge."
        tip=$(git rev-parse "origin/$TARGET")
    elif git merge-base --is-ancestor "origin/$TARGET" "$COMMIT"; then
        tip=$(git rev-parse "$COMMIT")
        push "$tip"
        echo "✓ $TARGET moved forward to ${tip:0:7}"
    elif [ "$TARGET" = main ]; then
        echo "::error::main has commits that are not in $SOURCE. Merge main into dev and push dev again."
        exit 1
    else
        git checkout --quiet --detach "origin/$TARGET"
        git merge --no-ff -m "Merge branch '$SOURCE' into $TARGET" "$COMMIT" || {
            git merge --abort 2>/dev/null || true
            echo "::error::Conflict between $SOURCE and $TARGET: merge them by hand and push $TARGET."
            exit 1
        }
        tip=$(git rev-parse HEAD)
        push "$tip"
        echo "✓ $SOURCE merged into $TARGET (${tip:0:7})"
    fi

    # Se o commit já tiver uma execução (por exemplo, de um push manual), não arranca outra
    for workflow in "$@"; do
        runs=$(gh run list --workflow "$workflow" --branch "$TARGET" --commit "$tip" --limit 1 --json databaseId --jq length)
        if [ "$runs" != 0 ]; then
            echo "$workflow already ran or is running for ${tip:0:7}: not started again."
            continue
        fi
        for attempt in 1 2 3; do
            if gh workflow run "$workflow" --ref "$TARGET"; then
                echo "✓ $workflow started on $TARGET"
                continue 2
            fi
            [ "$attempt" = 3 ] || sleep "$WAIT"
        done
        echo "::error::$workflow did not start on $TARGET: start it in Actions › Run workflow."
        exit 1
    done
}

main "$@"
exit
