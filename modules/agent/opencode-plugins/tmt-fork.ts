import { Plugin } from "@opencode/plugin"
import { spawnSync } from "node:child_process"

function tmt(args: string[]) {
  return spawnSync("tmt", args, { encoding: "utf8" })
}

export default Plugin.define({
  id: "tmt-fork",
  async setup(ctx) {
    await ctx.session.hook("fork", async ({ sessionID }) => {
      const created = tmt(["__fork", "--dir", ctx.location.directory])
      if (created.status !== 0) {
        console.error(`tmt-fork: ${created.stderr.trim()}`)
        return
      }
      const line = created.stdout.trim().split("\n").pop() ?? ""
      let task: { dir?: string; topic?: string }
      try {
        task = JSON.parse(line)
      } catch (err) {
        console.error(`tmt-fork: could not parse tmt output: ${err}`)
        return
      }
      if (!task.dir || !task.topic) return
      try {
        await ctx.session.move({ sessionID, directory: task.dir })
      } catch (err) {
        console.error(`tmt-fork: could not move session: ${err}`)
        return
      }
      const opened = tmt(["open", "-d", "--agent-args", `--session ${sessionID}`, task.topic])
      if (opened.status !== 0) {
        console.error(`tmt-fork: ${opened.stderr.trim()}`)
      }
    })
  },
})
