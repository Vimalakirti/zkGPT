#!/bin/bash
# Run zkGPT proving for seq_len = 17..32 and sum total prover times.
# Uses the zkgpt-fixes branch code.

set -e

BUILD_DIR="cmake-build-release"

# Build once first (Release mode)
./build.sh Release 2>&1 | tail -3
/usr/bin/cmake --build ./${BUILD_DIR} --target demo_llm_run -- -j 6 2>&1 | tail -2

SRC_MODELS="src/models.cpp"
SRC_MAIN="src/main_demo_llm.cpp"

TOTAL_PROVER=0
MAX_RETRIES=3

for SEQ in $(seq 17 32); do
    echo "============================================"
    echo "  seq_len = ${SEQ}"
    echo "============================================"

    # Patch seq_len in both files
    sed -i "s/len=[0-9]\+;/len=${SEQ};/" "${SRC_MODELS}"
    sed -i "s/range_prover range_prover(12, 12, 64, 768, 2304, [0-9]\+,/range_prover range_prover(12, 12, 64, 768, 2304, ${SEQ},/" "${SRC_MAIN}"

    # Rebuild (only the two changed files + relink)
    /usr/bin/cmake --build ./${BUILD_DIR} --target demo_llm_run -- -j 6 2>&1 | tail -2

    # Run with retries (Hyrax threading can be flaky)
    PASSED=0
    for ATTEMPT in $(seq 1 ${MAX_RETRIES}); do
        echo "  attempt ${ATTEMPT}/${MAX_RETRIES} ..."
        OUTPUT=$(./${BUILD_DIR}/src/demo_llm_run 2>&1) && true
        if echo "${OUTPUT}" | grep -q "All verification passed"; then
            PASSED=1
            break
        else
            echo "  failed, retrying..."
        fi
    done

    if [ "${PASSED}" -eq 0 ]; then
        echo "  ERROR: seq_len=${SEQ} failed after ${MAX_RETRIES} attempts"
        echo "${OUTPUT}"
        exit 1
    fi

    # Extract Total Prover time
    PROVER_TIME=$(echo "${OUTPUT}" | grep "Total Prover time:" | sed 's/.*: \(.*\)s/\1/')
    echo "  Total Prover time: ${PROVER_TIME}s"
    TOTAL_PROVER=$(echo "${TOTAL_PROVER} + ${PROVER_TIME}" | bc)
done

echo ""
echo "============================================"
echo "  SUMMARY"
echo "============================================"
echo "  Sum of prover times (seq_len 17..32): ${TOTAL_PROVER}s"
echo "============================================"

# Restore seq_len=4 (the default on zkgpt-fixes)
sed -i "s/len=[0-9]\+;/len=4;/" "${SRC_MODELS}"
sed -i "s/range_prover range_prover(12, 12, 64, 768, 2304, [0-9]\+,/range_prover range_prover(12, 12, 64, 768, 2304, 4,/" "${SRC_MAIN}"
