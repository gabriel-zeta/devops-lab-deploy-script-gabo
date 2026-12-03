# Submission

Fork URL: https://github.com/gabriel-zeta/devops-lab-deploy-script-gabo

## Files to commit

- [X ] `deploy.sh`: your deployment script, committed to the repo

## Questions

Answer in your own words. Where a question asks for output, paste it in a code block.

### Q1. Walk through your script step by step. Which part guarantees the site never serves a half-copied release, and why does swapping a symlink do that?

**Your answer:**

The script first checks the version exists, then saves which release current points to, so it knows where to go back. It copies the new release into a temporary folder and renames it into releases. Then it moves the current symlink and restarts the app. If the health check fails, it switches back to the previous release and exits 1. At the end it keeps only the 3 newest releases.

What protects the site is that production only changes through renames. The slow copy happens on the side, and the symlink is swapped with mv -T. Anyone hitting the site sees either the old release or the new one, never a mix.

### Q2. Paste what your script printed when it deployed the broken version v1.2.0. How did it detect the problem and what exactly did it do to recover?

**Your answer:**

~~~
14:36:33 deploy v1.2.0 (previous: v1.1.0)
14:36:33 copying v1.2.0 to releases/
14:36:33 switching current -> v1.2.0
14:36:44 health check FAILED for v1.2.0, rolling back
14:36:45 rolled back to v1.1.0
~~~
After the switch, the script called /healthz for 10 seconds and kept getting HTTP 500, so the check failed. It then pointed current back to v1.1.0, restarted the app and exited with code 1. The site was broken for about 11 seconds.

### Q3. Paste the output of `./verify.sh`. It must end with **ALL CHECKS PASSED**.

**Your answer:**

~~~
== The script ==
PASS  deploy.sh exists and is executable
PASS  valid bash syntax
PASS  uses strict mode (set -euo pipefail)
PASS  uses a trap for cleanup
PASS  has a usage message
== Bad input ==
PASS  no arguments: usage and exit code 2
PASS  unknown version: exit code 2, nothing deployed
== First deploys ==
PASS  v1.0.0 deploys (exit 0)
PASS  current points at releases/v1.0.0
PASS  the app answers with version 1.0.0
PASS  v1.1.0 deploys (exit 0) and is live
== The broken release ==
PASS  v1.2.0 is unhealthy: the script exits non-zero
PASS  ...and rolled back: current is still v1.1.0
PASS  ...and the site is up and serving 1.1.0
PASS  ...and the output says what happened (rollback)
== Repeat, prune, log ==
PASS  deploying the current version again is harmless (exit 0)
PASS  v1.5.0 is live after three more deploys
PASS  at most 3 release directories are kept
PASS  no temp or half-copied directories are left behind
PASS  the current release was never pruned
PASS  deploy.log has timestamped lines for every step

ALL CHECKS PASSED (21/21)
~~~

### Q4. **Tear down.** Paste the output of `./verify-teardown.sh`. It must end with **TEARDOWN VERIFIED**.

**Your answer:**

~~~
gabo@gz:~$ cd ~/DevOpsIH/Projects/devops-lab-deploy-script-gabo
./teardown.sh
./verify-teardown.sh | tee ~/teardown-output.txt
Lab environment removed.
PASS  /home/gabo/deploy-lab is gone
PASS  the app is stopped (nothing listens on 8090)
PASS  no 'python3 app.py' process is left

TEARDOWN VERIFIED (3/3)
~~~
