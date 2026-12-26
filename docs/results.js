// Benchmark results shown on the site. Seconds and pass/fail per task; null = not measured yet.
window.CSYOS_RESULTS = {
  tasks: ["install a missing tool", "keep a server running", "clean up leftovers", "fix a hanging script", "fix a Python bug",
          "fix a Node project", "build a C program", "publish with nginx", "take a screenshot", "summarize a CSV"],
  systems: [
    { name: "csyOS", seconds: [56, 14, 15, 8, 8, 9, 7, 27, 464, 9], passed: Array(10).fill(true), total: 618, note: "1 run, 2026-12-26, 4 GB RAM" },
    { name: "T3OS", seconds: null },
    { name: "Ubuntu Server", seconds: null }
  ]
};
