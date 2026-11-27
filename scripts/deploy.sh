#!/usr/bin/env bash
# One shot setup: deploy, assign permissions, run tests, load fictional sample data, score every open lead.
# Usage: ./scripts/deploy.sh <org alias>
set -euo pipefail
ORG="${1:-lead-scoring}"
TESTS="--tests LeadScoringEngineTest --tests LeadAiServiceTest --tests LeadScoringActionsTest --tests LeadScoreControllersTest"
sf project deploy start --source-dir force-app --target-org "$ORG" --test-level RunSpecifiedTests $TESTS --wait 30
sf org assign permset --name Lead_Scoring_Admin --target-org "$ORG" || true
sf apex run test --target-org "$ORG" --class-names LeadScoringEngineTest --class-names LeadAiServiceTest \
  --class-names LeadScoringActionsTest --class-names LeadScoreControllersTest --code-coverage --result-format human --wait 30
sf apex run --file scripts/apex/load-sample-data.apex --target-org "$ORG"
sf apex run --file scripts/apex/rescore-all.apex --target-org "$ORG"
echo "Done. Open the dashboard: sf org open --target-org $ORG --path lightning/n/Lead_Score_Dashboard"
