# This landing zone vs AWS Control Tower and Landing Zone Accelerator

Write this after trying Control Tower in a test organisation (week 10). The prompts are there to
make you compare with real observations, not the marketing pages.

## What Control Tower set up for me

- Accounts it created (log archive, audit):
- Controls (guardrails) on by default, and how many:
- Account Factory: how a new account is requested:
- Time from "set up landing zone" to done:

## Side by side

| | My Terraform landing zone | Control Tower | Landing Zone Accelerator |
| --- | --- | --- | --- |
| How it's defined | Terraform in Git, reviewed by pull request | Console and API, plus Account Factory for Terraform if wanted | CDK and a config file, deployed by a pipeline |
| Guardrails | My SCPs | Managed controls (preventive, detective, proactive) | SCPs plus many compliance-oriented options |
| Logging | Org CloudTrail, Config, GuardDuty, Security Hub | Built in | Built in, configurable |
| Networking | Transit Gateway hub I built | Not included | Included (hub, endpoints, firewall) |
| Changing it | Edit code, plan, apply | Some settings fixed by Control Tower | Edit config, pipeline redeploys |
| Learning value | High: I built every piece | Medium | Medium |
| Best fit | | | |

## What I'd recommend

- A five-person startup:
- A 200-person scale-up:
- A UK public sector body:

## What I learned
