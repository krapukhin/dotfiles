import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { execFileSync } from "node:child_process";
import { existsSync, lstatSync, readFileSync, realpathSync } from "node:fs";
import { createRequire } from "node:module";
import { homedir } from "node:os";
import { basename, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const agent = process.env.PI_CODING_AGENT_DIR || resolve(homedir(), ".pi/agent");
const source = realpathSync(fileURLToPath(import.meta.url));
const installed = resolve(agent, "extensions/agent-guard.ts");
const protectedFiles = new Set([source, installed]);

function absolutePath(path: string, cwd: string) {
  return resolve(cwd, path.replace(/^@/, "").replace(/^(~|\$HOME|\$\{HOME\})(?=\/)/, homedir()));
}

const permissions = "agents-permissions.json";

// Разрешение действует только для отдельной команды с буквальным путём и адресатом.
function permitted(command: string, cwd: string) {
  const match = /^git(?:[ \t]+-C[ \t]+([a-zA-Z0-9_./-]+))?[ \t]+(commit|push)(.*)$/u.exec(command.trim());
  if (!match) return false;
  const [, dir, action, tail] = match;
  if (action === "commit") {
    if (!/^(?:[ \t]+(?:[\w./:@=-]+|'[^']*'|"[^"$`\\]*"))*$/u.test(tail)) return false;
  } else if (tail && !/^(?:[ \t]+(?:-u|--set-upstream|--dry-run))*[ \t]+origin(?:[ \t]+[A-Za-z0-9_][A-Za-z0-9_./-]*)?$/.test(tail)) return false;

  const git = (...args: string[]) => execFileSync("git", args, {
    cwd: resolve(cwd, dir ?? "."), encoding: "utf8", timeout: 2000, stdio: ["ignore", "pipe", "pipe"],
  }).replace(/\n$/, "");
  try {
    const path = resolve(git("rev-parse", "--absolute-git-dir"), permissions);
    const stat = lstatSync(path);
    if (!stat.isFile() || stat.size > 4096) return false;
    const policy = JSON.parse(readFileSync(path, "utf8"));
    const repo = policy.repository;
    if (policy[action] !== true || typeof repo !== "string" || !/^github\.com\/[\w-]+\/[\w.-]+$/.test(repo)) return false;
    const urls = [`https://${repo}`, `ssh://git@${repo}`, `git@${repo.replace("/", ":")}`];
    const matches = (url: string) => urls.some(base => url === base || url === `${base}.git`);
    if (git("remote") !== "origin" || !matches(git("remote", "get-url", "--all", "origin")) ||
        !matches(git("remote", "get-url", "--push", "--all", "origin"))) return false;
    if (action === "push") {
      // Не допускаем скрытые назначения, принудительные refspec и пуш из подмодулей.
      const keys = git("config", "--name-only", "--list").split("\n");
      if (keys.some(key => /^(remote\.origin\.(push|mirror|receivepack)|push\.recursesubmodules|submodule\.recurse)$/i.test(key))) return false;
      if (!tail) {
        const branch = git("symbolic-ref", "--short", "HEAD");
        for (const key of ["remote.pushdefault", `branch.${branch}.pushremote`, `branch.${branch}.remote`]) {
          if (keys.includes(key) && git("config", "--get", key) !== "origin") return false;
        }
      }
    }
    return true;
  } catch {
    return false;
  }
}

function protectedPath(path: string, cwd: string, includeParents = false) {
  const absolute = absolutePath(path, cwd);
  const target = existsSync(absolute) ? realpathSync(absolute) : absolute;
  if (basename(absolute) === permissions || basename(target) === permissions) return true;
  if (protectedFiles.has(absolute) || protectedFiles.has(target)) return true;
  return includeParents && [...protectedFiles].some(file => file.startsWith(target + "/"));
}

function gitRule(args: string[]) {
  let i = 0;
  while (args[i]?.startsWith("-")) {
    const option = args[i++];
    if (["-c", "-C", "--git-dir", "--work-tree", "--namespace", "--config-env"].includes(option)) i++;
  }
  const action = args[i++];
  const rest = args.slice(i);
  const flags = rest.slice(0, rest.includes("--") ? rest.indexOf("--") : rest.length);
  const flag = (short: string, long: string) => flags.some(s => s === long || (/^-[a-zA-Z]+$/.test(s) && s.includes(short)));
  const force = flag("f", "--force");
  switch (action) {
    case "commit": case "commit-tree": case "push": case "send-pack": return `git ${action}`;
    case "reset": if (flags.includes("--hard")) return "git reset --hard"; break;
    case "clean": if (!flag("n", "--dry-run")) return "git clean без --dry-run"; break;
    case "branch":
      if (flag("D", "-D") || (force && flag("d", "--delete"))) return "принудительное удаление ветки";
      break;
    case "stash": if (rest.some(s => s === "drop" || s === "clear")) return "удаление stash"; break;
  }
}

// Проверяем текст до запуска оболочки. Это не изоляция произвольных скриптов.
function shellRule(command: string, cwd: string): string | undefined {
  const text = command.replace(/\\\n/g, "");
  const words = text.match(/(?:[^\s;&|()`<>"'\\]|\\.|'[^']*'|"(?:\\.|[^"\\])*")+|[;&|()`<>\n]/g) ?? [];
  const tokens = words.map(word => word.replace(/["'\\]/g, ""));
  let dir = cwd;
  let start = 0;
  for (let end = 0; end <= tokens.length; end++) {
    if (end < tokens.length && !/^[;&|()`\n]$/.test(tokens[end])) continue;
    const part = tokens.slice(start, end);
    start = end + 1;
    for (let i = 0; i < part.length; i++) {
      const name = basename(part[i]);
      if (name === "cd" && part[i + 1]) dir = absolutePath(part[i + 1], dir);
      if (["sudo", "sudoedit", "su", "doas", "pkexec"].includes(name)) return "повышение привилегий";
      if (name === "git" || name.startsWith("git-")) {
        const args = part.slice(i + 1).filter((s, j) => !/^[<>]$/.test(s) && !/^[<>]$/.test(part[i + j]));
        if (name !== "git") args.unshift(name.slice(4));
        const reason = gitRule(args);
        if (reason) return reason;
      }
      if ((name === "gh" || name === "glab") && /^(pr|mr)$/.test(part[i + 1]) && part[i + 2] === "merge") return "слияние PR/MR";
      if (/^(bash|sh|dash|zsh|ksh)$/.test(name)) {
        const option = part.findIndex((s, j) => j > i && /^-[a-zA-Z]*c[a-zA-Z]*$/.test(s));
        if (option !== -1 && part[option + 1]) {
          const script = words[end - part.length + option + 1];
          const reason = shellRule(script.replace(/^(['"])([\s\S]*)\1$/, "$2"), dir);
          if (reason) return reason;
        }
      }
    }
    if (part.some(s => /^(>|rm|unlink|mv|cp|ln|tee|sed|truncate|install|chmod|chown|touch|patch|perl|python[\d.]*|node|dd|rsync|shred)$/.test(basename(s)))) {
      const movesTree = part.some(s => /^(rm|mv|unlink)$/.test(basename(s)));
      if (part.some(s => s.includes("agent-guard.ts") || s.includes(permissions) || protectedPath(s, dir, movesTree))) return "изменение хука или разрешений";
    }
  }
  // Подстановка команд работает и внутри двойных кавычек.
  for (const match of text.matchAll(/\$\(([^()]*)\)|`([^`]*)`/g)) {
    const reason = shellRule(match[1] ?? match[2], cwd);
    if (reason) return reason;
  }
}

export default function (pi: ExtensionAPI) {
  let registration: { dispose(): void } | undefined;
  pi.on("session_start", async (_, ctx) => {
    registration?.dispose();
    registration = undefined;
    const api = createRequire(resolve(agent, "npm/package.json")).resolve("pi-subagents/required-child-extensions");
    const { registerRequiredChildExtensions } = await import(api);
    registration = registerRequiredChildExtensions({
      sessionId: ctx.sessionManager.getSessionId(),
      extensions: [{ id: "agent-guard", path: source }],
      requireForAllRunners: true,
    });
  });
  pi.on("session_shutdown", () => {
    registration?.dispose();
    registration = undefined;
  });
  pi.on("tool_call", (event, ctx) => {
    let rule: string | undefined;
    if (event.toolName === "bash" || event.toolName === "powershell") rule = shellRule(event.input.command as string, ctx.cwd);
    if (event.toolName === "bash" && (rule === "git commit" || rule === "git push") && permitted(event.input.command as string, ctx.cwd)) return;
    if ((event.toolName === "edit" || event.toolName === "write") && protectedPath(event.input.path as string, ctx.cwd)) rule = "изменение хука или разрешений";
    if (!registration && ["subagent", "subagent_resume", "subagent_workflow"].includes(event.toolName)) rule = "запуск субагента без защиты";
    if (rule) return { block: true, reason: `Pi: запрещено – ${rule}. Не обходи запрет. Оставь действие пользователю.` };
  });
}
