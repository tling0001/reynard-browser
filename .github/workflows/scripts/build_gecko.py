import os
import signal
import subprocess
import sys
import time

JOB_TIME_LIMIT = 360 * 60
CHECKPOINT_TIME = 45 * 60
# Save progress well before the hosted runner's six-hour job limit.
MAX_STAGE_TIME = 3 * 60 * 60
SHUTDOWN_GRACE = 120

def build_command():
    if os.environ["GECKO_RESUME"] == "true":
        return ["./engine/firefox/mach", "build"]

    command = ["./tools/development/build-gecko.sh"]
    if os.environ["GECKO_VARIANT"] == "nojemalloc":
        command.append("--disable-jemalloc")
    return command

def stop(build):
    os.killpg(build.pid, signal.SIGTERM)

    deadline = time.monotonic() + SHUTDOWN_GRACE
    while time.monotonic() < deadline:
        build.poll()
        try:
            os.killpg(build.pid, 0)
        except (ProcessLookupError, PermissionError):
            return
        time.sleep(1)

    os.killpg(build.pid, signal.SIGKILL)
    sys.exit("Gecko build did not stop in time to save a checkpoint.")

def main():
    build = subprocess.Popen(build_command(), start_new_session=True)

    if os.environ["GECKO_FINAL_STAGE"] == "true":
        return build.wait()

    deadline = min(
        int(os.environ["JOB_STARTED"]) + JOB_TIME_LIMIT - CHECKPOINT_TIME,
        time.time() + MAX_STAGE_TIME,
    )
    try:
        return build.wait(timeout=deadline - time.time())
    except subprocess.TimeoutExpired:
        stop(build)

    with open(os.environ["GITHUB_OUTPUT"], "a") as output:
        output.write("timed_out=true\n")
    return 0

if __name__ == "__main__":
    sys.exit(main())
