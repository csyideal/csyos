// Benchmark results shown on the site. Seconds and pass/fail per task; null = not measured yet.
// With several runs, seconds and total are medians, and a job counts as done when most runs passed it. The big percentages appear by themselves at 3 runs.
window.CSYOS_RESULTS = {
  tasks: ["install a missing tool", "keep a server running", "clean up leftovers", "fix a hanging script", "fix a Python bug",
          "fix a Node project", "build a C program", "publish with nginx", "take a screenshot", "summarize a CSV"],
  systems: [
    { name: "csyOS", seconds: [47, 13, 14, 8, 8, 12, 7, 22, 10, 8], passed: Array(10).fill(true), total: 159, runs: 3, note: "version 0.1.0, median of 3 runs, 2026-12-27, 8 GB RAM" },
    // Job 3 passed in 1 of 3 runs, so it counts as not done.
    { name: "Ubuntu Server", seconds: [65, 11, 13, 10, 9, 219, 8, 26, 770, 8], passed: [true, true, false, true, true, true, true, true, true, true], total: 1192, runs: 3, note: "median of 3 runs, 2026-12-26, 8 GB RAM" }
  ]
};
// bench/machine-check.sh, 2026-12-27. 1 = passed, in the order of items. csyOS passed 20 before the fixes.
window.CSYOS_CHECK = {
  items: ["tool: git", "tool: gh", "tool: curl", "tool: jq", "tool: rg", "tool: fd", "tool: tmux", "tool: unzip", "tool: zip", "tool: python3", "tool: pip3", "tool: node", "tool: npm", "tool: cc", "tool: make", "tool: cmake", "tool: sqlite3", "tool: ffmpeg", "tool: convert", "tool: docker", "python can make a virtual environment", "sudo works without a password", "a browser takes a screenshot with its sandbox on", "programs can use the sandbox that browsers need", "a virtual screen can start", "sleep is off", "it restarts after a kernel crash", "/tmp is on the disk, not in memory", "enough watched files for dev servers (524288)", "enough watchers per user (512)", "enough open files (65536)", "a plain shell finds claude", "a plain shell finds node", "there is a way back after a bad change", "there is a manager for jobs that must keep running"],
  systems: [
    { name: "Ubuntu Server", color: 1, passed: "10110010010000000000010000000010000" },
    { name: "csyOS", color: 0, passed: "11111111111111111100111111111111111" }
  ]
};
// The address of the public repository. Empty: the page says that the code is not public yet.
window.CSYOS_REPO = "";
