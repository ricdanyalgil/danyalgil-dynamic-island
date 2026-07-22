const vscode = require('vscode');
const http = require('http');
const crypto = require('crypto');
const { execFile } = require('child_process');
const { promisify } = require('util');

const execFileAsync = promisify(execFile);

const executionIds = new WeakMap();
const sessionIds = new WeakMap();
const states = new Map();

function enabled() {
  return vscode.workspace
    .getConfiguration('danyalgilIsland.terminalBridge')
    .get('enabled', true);
}

function islandRequest(path, parameters, waitForResponse = false) {
  return new Promise((resolve, reject) => {
    const query = new URLSearchParams(parameters).toString();
    const request = http.request({
      hostname: '127.0.0.1',
      port: 9876,
      path: `${path}?${query}`,
      method: 'GET'
    }, response => {
      let body = '';
      response.setEncoding('utf8');
      response.on('data', chunk => { body += chunk; });
      response.on('end', () => {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          resolve(body);
        } else {
          reject(new Error(`Island HTTP ${response.statusCode}`));
        }
      });
    });
    request.on('error', reject);
    if (!waitForResponse) {
      request.setTimeout(1500, () => request.destroy(new Error('Island timeout')));
    }
    request.end();
  });
}

function stripTerminalCodes(value) {
  return value
    .replace(/\x1b\][^\x07]*(?:\x07|\x1b\\)/g, '')
    .replace(/\x1b\[[0-?]*[ -/]*[@-~]/g, '')
    .replace(/\r/g, '\n')
    .replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, '');
}

async function activeProcessName(shellProcessId) {
  if (!shellProcessId) return 'Terminal';
  let processId = shellProcessId;
  let fallback;
  try {
    for (let depth = 0; depth < 5; depth += 1) {
      const { stdout: childOutput } = await execFileAsync('/usr/bin/pgrep', ['-P', String(processId)]);
      const child = childOutput.trim().split(/\s+/)[0];
      if (!child) break;
      processId = Number(child);
      const { stdout: commandOutput } = await execFileAsync('/bin/ps', ['-o', 'command=', '-p', child]);
      const command = commandOutput.trim();
      if (!command) continue;
      if (/codex/i.test(command) && !/code-mode-host/i.test(command)) return 'Codex';
      if (/(^|\/)claude(?:\s|$)/i.test(command)) return 'Claude Code';
      if (/(^|\/)gemini(?:\s|$)/i.test(command)) return 'Gemini';
      if (/firebase/i.test(command)) fallback = 'Firebase';
      else if (/docker/i.test(command)) fallback = 'Docker';
      else if (/\bnpm\b|\bpnpm\b|\byarn\b/i.test(command)) fallback = 'Node';
      else fallback ||= 'Terminal';
    }
  } catch (_) {
    // An idle shell has no child process, which is expected.
  }
  return fallback || 'Terminal';
}

function projectName(cwd) {
  const folder = cwd && vscode.workspace.getWorkspaceFolder(cwd);
  return folder?.name || vscode.workspace.workspaceFolders?.[0]?.name || 'VS Code';
}

function usefulLines(buffer) {
  return buffer
    .split('\n')
    .map(line => line.replace(/\s+/g, ' ').trim())
    .filter(Boolean)
    .slice(-30);
}

function terminalSelection(targetIndex, selectedIndex = 0) {
  const delta = targetIndex - selectedIndex;
  const arrow = delta >= 0 ? '\x1b[B' : '\x1b[A';
  return { text: arrow.repeat(Math.abs(delta)) + '\r', execute: false };
}

function approvalPrompt(responseFor) {
  return {
    title: 'Permitir ação no terminal?',
    options: ['Yes', 'Yes, always', 'No', 'Other…'],
    input: true,
    responseFor
  };
}

function isActivityLogLabel(label) {
  const clean = label
    .replace(/[\u200B-\u200D\uFEFF]/g, '')
    .replace(/^[\s>*›»•·-]+/, '')
    .replace(/\s+/g, ' ')
    .trim();
  if (/^(?:ran|running|working|worked|explored|read|searched|edited|called|waited|build|test(?:s|ing)?)(?:\b|…|\.\.\.)/i.test(clean)) {
    return true;
  }
  // npm lifecycle headers look like `package@1.2.3 build` and are often
  // prefixed by `>` in terminal output. Allow npm's pre/post and named-script
  // variants, but always treat them as status lines rather than choices.
  return /^(?:@[\w.-]+\/)?[\w.-]+@\d+(?:\.\d+){1,3}(?:[-+][\w.-]+)?\s+(?:pre|post)?(?:build|test|dev|start|lint|check|typecheck)(?::[\w.-]+)?(?:\s+.*)?$/i
    .test(clean);
}

function detectPrompt(buffer) {
  const lines = usefulLines(buffer);
  if (lines.length === 0) return undefined;
  const recent = lines.slice(-16);
  const questionPattern = /(?:choose|select|choice|option|which|continue|confirm|escolh|selecione|op[cç][aã]o|continuar|confirmar)/i;

  const numbered = recent
    .map(line => {
      const match = line.match(/^(?:[>❯]\s*)?(\d+)[.)]\s+(.{1,100})$/);
      return match ? { line, value: match[1], label: match[2].trim() } : undefined;
    })
    .filter(item => item && !isActivityLogLabel(item.label));
  if (numbered.length >= 2) {
    const question = [...recent].reverse().find(line => questionPattern.test(line) && !numbered.some(item => item.line === line));
    const isApproval = numbered.some(item => /always|don.t ask|sempre|não pergunt/i.test(item.label))
      && numbered.some(item => /^(?:no|não)/i.test(item.label));
    if (isApproval) {
      const yes = numbered.find(item => /^(?:yes|sim)/i.test(item.label) && !/always|don.t ask|sempre/i.test(item.label));
      const always = numbered.find(item => /always|don.t ask|sempre|não pergunt/i.test(item.label));
      const no = numbered.find(item => /^(?:no|não)/i.test(item.label));
      const selectedIndex = Math.max(numbered.findIndex(item => /^[>❯]/.test(item.line)), 0);
      const targetIndex = item => Math.max(numbered.indexOf(item), 0);
      return approvalPrompt(answer => {
        if (answer === 'Yes') return terminalSelection(targetIndex(yes), selectedIndex);
        if (answer === 'Yes, always') return terminalSelection(targetIndex(always), selectedIndex);
        const denial = terminalSelection(targetIndex(no), selectedIndex);
        if (answer === 'No') return denial;
        return { ...denial, followUp: answer };
      });
    }
    // Numbered build/test output is common in agent transcripts. Only turn
    // it into buttons when a real question appears immediately nearby.
    if (!question) return undefined;
    const options = numbered.map(item => `${item.value}. ${item.label}`);
    return {
      title: question || 'Escolha uma opção no terminal',
      options,
      input: true,
      responseFor(answer) {
        const selected = numbered[options.indexOf(answer)];
        return { text: selected ? selected.value : answer, execute: true };
      }
    };
  }

  const yesNo = [...recent].reverse().find(line =>
    /(?:\?|:)\s*(?:\[(?:y\/n|Y\/n|y\/N)\]|\((?:y\/n|Y\/n|y\/N)\))\s*$/i.test(line)
  );
  if (yesNo) {
    return {
      title: yesNo,
      options: ['Sim', 'Não'],
      input: false,
      responseFor(answer) {
        return { text: answer === 'Sim' ? 'y' : 'n', execute: true };
      }
    };
  }

  const visualOptions = recent
    .map((line, index) => {
      const match = line.match(/^([>❯●○])\s+(.{1,100})$/);
      if (!match || isActivityLogLabel(match[2])) return undefined;
      return { line, index, selected: /[>❯●]/.test(match[1]), label: match[2].trim() };
    })
    .filter(Boolean);
  if (visualOptions.length >= 2) {
    const selectedIndex = Math.max(visualOptions.findIndex(item => item.selected), 0);
    const question = [...recent].reverse().find(line => questionPattern.test(line) && !visualOptions.some(item => item.line === line));
    const options = visualOptions.map(item => item.label);
    const isApproval = options.some(option => /always|don.t ask|sempre|não pergunt/i.test(option))
      && options.some(option => /^(?:no|não)/i.test(option));
    if (isApproval) {
      const indexFor = pattern => Math.max(options.findIndex(option => pattern.test(option)), 0);
      const selection = target => {
        const delta = target - selectedIndex;
        const arrow = delta >= 0 ? '\x1b[B' : '\x1b[A';
        return arrow.repeat(Math.abs(delta)) + '\r';
      };
      return approvalPrompt(answer => {
          if (answer === 'Yes') return { text: selection(indexFor(/^(?:yes|sim)/i)), execute: false };
          if (answer === 'Yes, always') return { text: selection(indexFor(/always|don.t ask|sempre/i)), execute: false };
          const noSelection = selection(indexFor(/^(?:no|não)/i));
          if (answer === 'No') return { text: noSelection, execute: false };
          return { text: noSelection, execute: false, followUp: answer };
      });
    }
    // A pair of status bullets (for example “Ran npm run build” and “Ran
    // npm test”) is not a choice prompt. Require explicit question context.
    if (!question) return undefined;
    return {
      title: question || 'Escolha uma opção no terminal',
      options,
      input: true,
      responseFor(answer) {
        const target = options.indexOf(answer);
        if (target < 0) return { text: answer, execute: true };
        const delta = target - selectedIndex;
        const arrow = delta >= 0 ? '\x1b[B' : '\x1b[A';
        return { text: arrow.repeat(Math.abs(delta)) + '\r', execute: false };
      }
    };
  }

  const last = recent[recent.length - 1];
  const combined = recent.join(' ');
  if (/(?:would you like to run|allow this (?:command|action)|approve this|do you want to proceed|deseja executar|permitir este comando)/i.test(combined)) {
    return approvalPrompt(answer => {
      if (answer === 'Yes') return terminalSelection(0);
      if (answer === 'Yes, always') return terminalSelection(1);
      const denial = terminalSelection(2);
      if (answer === 'No') return denial;
      return { ...denial, followUp: answer };
    });
  }
  const inputPrompt = /(?:enter|type|provide|name|value|branch|digite|informe|nome|valor|ramo).{0,80}(?:\?|:)$/i;
  const sensitive = /password|passphrase|secret|token|senha|segredo/i;
  if (inputPrompt.test(last) && !sensitive.test(last)) {
    return {
      title: last,
      options: [],
      input: true,
      responseFor(answer) { return { text: answer, execute: true }; }
    };
  }
  return undefined;
}

async function showPrompt(state, prompt) {
  const signature = `${prompt.title}|${prompt.options.join('|')}`;
  if (state.waitingForPrompt || state.seenPrompts.has(signature)) return;
  state.waitingForPrompt = true;
  state.seenPrompts.add(signature);
  try {
    const answer = await islandRequest('/prompt', {
      app: `VS Code · ${state.terminal.name}`,
      title: prompt.title.slice(0, 180),
      options: JSON.stringify(prompt.options),
      input: String(prompt.input),
      placeholder: 'Digite uma resposta'
    }, true);
    if (answer) {
      const response = prompt.responseFor(answer);
      state.terminal.sendText(response.text, response.execute);
      if (response.followUp) {
        setTimeout(() => state.terminal.sendText(response.followUp, true), 300);
      }
    }
  } catch (_) {
    // The island may be restarting or unavailable; leave the terminal untouched.
  } finally {
    state.waitingForPrompt = false;
    state.buffer = '';
  }
}

async function readExecutionOutput(state, execution) {
  try {
    for await (const chunk of execution.read()) {
      state.buffer = (state.buffer + stripTerminalCodes(chunk)).slice(-12000);
      clearTimeout(state.detectTimer);
      state.detectTimer = setTimeout(() => {
        const prompt = detectPrompt(state.buffer);
        if (prompt) void showPrompt(state, prompt);
      }, 220);
    }
  } catch (_) {
    // Shell integrations can end before their output stream is attached.
  }
}

function activate(context) {
  async function showTerminalSession(terminal) {
    if (!enabled() || sessionIds.has(terminal)) return;
    try {
      const processId = await terminal.processId;
      const id = `session-${processId || crypto.randomUUID()}`;
      const command = await activeProcessName(processId);
      const workspaceName = projectName(terminal.shellIntegration?.cwd);
      sessionIds.set(terminal, id);
      await islandRequest('/terminal/start', {
        id,
        terminal: workspaceName,
        command
      });
    } catch (_) {}
  }

  for (const terminal of vscode.window.terminals) void showTerminalSession(terminal);
  context.subscriptions.push(vscode.window.onDidOpenTerminal(terminal => {
    void showTerminalSession(terminal);
  }));
  context.subscriptions.push(vscode.window.onDidCloseTerminal(terminal => {
    const id = sessionIds.get(terminal);
    if (id) {
      void islandRequest('/terminal/end', { id, notify: 'false' }).catch(() => {});
      sessionIds.delete(terminal);
    }
  }));

  context.subscriptions.push(vscode.window.onDidStartTerminalShellExecution(event => {
    if (!enabled()) return;
    const sessionId = sessionIds.get(event.terminal);
    if (sessionId) {
      void islandRequest('/terminal/end', { id: sessionId, notify: 'false' }).catch(() => {});
      sessionIds.delete(event.terminal);
    }
    const id = crypto.randomUUID();
    const command = event.execution.commandLine.value || 'Comando do terminal';
    const workspaceName = projectName(event.execution.cwd);
    const state = {
      id,
      terminal: event.terminal,
      workspaceName,
      command,
      buffer: '',
      waitingForPrompt: false,
      seenPrompts: new Set(),
      detectTimer: undefined
    };
    executionIds.set(event.execution, id);
    states.set(id, state);
    void islandRequest('/terminal/start', {
      id,
      terminal: workspaceName,
      command
    }).catch(() => {});
    void readExecutionOutput(state, event.execution);
  }));

  context.subscriptions.push(vscode.window.onDidEndTerminalShellExecution(event => {
    const id = executionIds.get(event.execution);
    if (!id) return;
    const state = states.get(id);
    if (state?.detectTimer) clearTimeout(state.detectTimer);
    states.delete(id);
    void islandRequest('/terminal/end', {
      id,
      exitCode: event.exitCode === undefined ? '' : String(event.exitCode),
      notify: 'true'
    }).catch(() => {});
    void showTerminalSession(event.terminal);
  }));
}

function deactivate() {}

module.exports = {
  activate,
  deactivate,
  __test: { detectPrompt, terminalSelection }
};
