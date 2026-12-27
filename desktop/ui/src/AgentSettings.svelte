<!-- Settings ▸ AI ▸ Agents (AgentsPane.swift, MCPAgentTiles.swift, CommandLineRow.swift, AgentProfilesLine.swift, AnsweredAgentRow.swift). -->
<script lang="ts">
  import type { Snippet } from "svelte";
  import AgentFace from "./AgentFace.svelte";
  import SettingsBand from "./SettingsBand.svelte";
  import type { AgentSettings, Command } from "./host";
  import { t } from "./l10n";

  let { agents, send, cards }: { agents: AgentSettings; send: (c: Command) => void; cards: Snippet } = $props();
  const act = (title: string, name?: string, more: { id?: string; on?: boolean } = {}) => send({ do: "agents", title, ...(name ? { name } : {}), ...more });
  const tiles = $derived(agents.tiles.filter((a) => a.popular)), others = $derived(agents.tiles.filter((a) => !a.popular));
  const listed = $derived(agents.allProfiles ? [] : agents.profiles.filter((p) => p.on));
  const mark = (colours: string[]) => (colours.length ? `linear-gradient(135deg, ${[...colours, ...(colours.length === 1 ? colours : [])].join(", ")})` : "gray");
</script>

<div class="body">
  <SettingsBand name="agents" />
  <p class="blurb">{t("Let the AI agents you already use, like Claude, Codex and Cursor, work in Cra: they open tabs, read pages and act in them, signed in as you. Pick yours and Cra adds itself to it.")}</p>
  <section class={["status", { on: agents.on }]}>
    <i class="face"><AgentFace side={34} fill={agents.on ? "#1c1c1f" : "gray"} outline="#fff" /></i>
    <div>
      <h2>{agents.on ? t("Agents can use Cra") : t("Agents can’t use Cra yet")}</h2>
      {#if agents.failure}<p class="failed" role="alert">{agents.failure}</p>{:else}<p>{agents.line}</p>{/if}
      <details class="profiles" onfocusout={(e) => { if (!e.currentTarget.contains(e.relatedTarget as Node | null)) e.currentTarget.open = false; }}>
        <summary title={t("Choose the profiles agents can access")}>{t("Profiles:")}{#each listed as p (p.id ?? "")}<i class="avatar" style:background={mark(p.colours)}>{p.name.slice(0, 1).toUpperCase()}</i>{/each}<b>{agents.profilesLine}</b></summary>
        <div role="menu">
          <button role="menuitemcheckbox" aria-checked={agents.allProfiles} onclick={() => act("allProfiles", undefined, { on: !agents.allProfiles })}>{t("All Profiles")}</button><hr />
          {#each agents.profiles as p (p.id ?? "")}<button role="menuitemcheckbox" aria-checked={p.on} onclick={() => act("profile", undefined, p.id ? { id: p.id } : {})}>{p.name}</button>{/each}
        </div>
      </details>
      {#if agents.names.length}<div class="names">{#each agents.names as name (name)}<span><AgentFace side={10} fill="currentColor" eyes="light-dark(#fff, #282828)" still />{name}</span>{/each}{#if agents.more}<span title={t("Every agent you answered is listed under Agents that asked.")}>{t("+%@ more", agents.more)}</span>{/if}</div>{/if}
    </div>
    <input type="checkbox" role="switch" aria-label={t("Allow local agents to control Cra")} checked={agents.on} onchange={(e) => act("allow", undefined, { on: e.currentTarget.checked })} />
  </section>
  {#if agents.profilesNote}<p class="foot">{agents.profilesNote}</p>{/if}

  <h3>{t("Connect an agent")}</h3>
  <section class="card">
    <div class="tiles">{#each tiles as a (a.id)}
      <div class={["tile", { added: a.state === "current" }]}>
        <button class="add" disabled={!a.installed} title={a.tip} aria-label="{a.name}: {a.word}" onclick={() => act("connect", a.id)}><i>{a.name.slice(0, 1)}</i><b>{a.name}</b><small class={a.state}>{a.word}</small></button>
        {#if a.state === "current" || a.state === "outdated"}<button class="remove" onclick={() => act("disconnect", a.id)}>{t("Remove")}</button>{/if}
      </div>{/each}</div>
    <div class="more">
      <select aria-label={t("Other Agent")} value="" onchange={(e) => { const id = e.currentTarget.value; e.currentTarget.value = ""; if (id) act("connect", id); }}>
        <option value="" disabled>{t("Other Agent")}</option>{#each others as a (a.id)}<option value={a.id} disabled={!a.installed}>{a.state === "current" ? "✓ " : ""}{a.name}</option>{/each}</select>
      <button class="plain" onclick={() => act("copyConfiguration")}>{t("Copy MCP Configuration")}</button>
    </div>
    {#if agents.message}<p class={["said", { failed: agents.failed }]} role="status">{agents.message}</p>{/if}
  </section>

  <h3>{t("Command line")}</h3>
  <section class="card row"><span><b>{t("The %@ command", agents.command.name)}</b><small>{t("Lets agents without MCP drive Cra from the shell.")}</small>
    {#if agents.command.message}<small class={{ failed: agents.command.failed }} role="status">{agents.command.message}</small>{/if}</span>
    <button class="plain" disabled={agents.command.current} onclick={() => act("installCommand")}>{agents.command.word}</button></section>

  {@render cards()}

  {#if agents.answered.length}
    <h3>{t("Agents that asked")}</h3>
    <section class="card">{#each agents.answered as a (a.id)}<div class="row" title={a.tip}><span><b>{a.title}</b><small class="path">{a.detail}</small></span>
      {#if a.path}<button class="plain" onclick={() => act("copyPath", a.id)}>{t("Copy Path")}</button><button class="plain" onclick={() => act("revealAgent", a.id)}>{t("Show in Folder")}</button>{/if}
      <button class="plain" onclick={() => act("forget", a.id)}>{t("Forget")}</button></div>{/each}</section>
    <p class="foot">{agents.answeredNote}</p>
  {/if}
  <button class="guide" onclick={() => { act("guide"); send({ do: "closeSettings" }); }}>{t("How agents use Cra")}</button>
</div>

<style>
  .body { flex: 1; min-width: 0; min-height: 0; box-sizing: border-box; overflow-y: auto; scrollbar-width: thin; scrollbar-gutter: stable both-edges; padding: 20px 54px; }
  p { margin: 0; font-size: 12px; color: var(--dim); }
  h2 { margin: 0 0 3px; font-size: 17px; font-weight: 600; }
  h3 { margin: 20px 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .blurb { margin: 0 10px 16px; font-size: 13px; color: inherit; }
  .failed { color: light-dark(#ff3b30, #ff453a); }
  .status { position: relative; display: flex; align-items: center; gap: 16px; padding: 16px; border-radius: 12px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .status.on { background: light-dark(rgb(52 199 89 / 0.06), rgb(48 209 88 / 0.06)); box-shadow: inset 0 0 0 1px rgb(52 199 89 / 0.35); }
  .status > div { flex: 1; min-width: 0; }
  .face { flex: none; display: grid; place-items: center; width: 64px; height: 64px; border-radius: 50%; background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .on .face { background: rgb(52 199 89 / 0.18); }
  .profiles { position: relative; margin-top: 6px; font-size: 12px; color: var(--dim); }
  summary { display: inline-flex; align-items: center; gap: 6px; list-style: none; border-radius: 5px; }
  summary b { font-weight: 500; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); }
  summary b::after { content: " ⌄"; color: var(--dim); }
  .avatar { display: grid; place-items: center; width: 18px; height: 18px; margin-right: -8px; border-radius: 50%; color: #fff; font: 600 8px var(--font); box-shadow: inset 0 0 0 1px rgb(255 255 255 / 0.25); }
  .avatar + b { margin-left: 8px; }
  [role=menu] { position: absolute; z-index: 2; left: 50px; top: calc(100% + 4px); min-width: 180px; padding: 5px; border-radius: 10px; color: light-dark(#000, #fff); background: light-dark(#f6f6f6, #28282a); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px var(--line); }
  [role=menu] button { display: block; width: 100%; padding: 4px 9px 4px 25px; border-radius: 5px; text-align: left; font-size: 13px; }
  [aria-checked=true]::before { content: "✓"; display: inline-block; width: 16px; margin-left: -16px; }
  [role=menu] button:hover, [role=menu] button:focus-visible { background: light-dark(#2f7cf6, #2f6fe0); color: #fff; outline: 0; }
  hr { margin: 4px 9px; border: 0; border-top: 1px solid var(--line); }
  .names { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 6px; }
  .names span { display: flex; align-items: center; gap: 4px; padding: 3px 7px; border-radius: 10px; font-size: 11px; font-weight: 500; background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .card { margin-bottom: 20px; padding: 0 10px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .row { display: flex; align-items: center; gap: 8px; min-height: 34px; padding-block: 9px; }
  .row + .row { border-top: 1px solid var(--line); }
  .row > span { flex: 1; min-width: 0; }
  .row b { display: block; font-weight: 400; }
  small { display: block; margin-top: 2px; font-size: 11px; color: var(--dim); }
  .path { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .tiles { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; padding-top: 10px; }
  .tile { position: relative; border-radius: 10px; background: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.04)); box-shadow: inset 0 0 0 1px light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); }
  .tile.added { box-shadow: inset 0 0 0 1.5px rgb(52 199 89 / 0.7); }
  .add { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 6px; width: 100%; min-height: 112px; border-radius: 10px; }
  .add:enabled:hover { background: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.04)); }
  .add:disabled { opacity: 0.45; }
  .add i { display: grid; place-items: center; width: 38px; height: 38px; border-radius: 9px; font: 600 18px var(--font); color: light-dark(#fff, #282828); background: light-dark(rgb(0 0 0 / 0.8), rgb(255 255 255 / 0.85)); }
  .add b { font-size: 12.5px; font-weight: 600; }
  .add small { margin: 0; padding: 2px 7px; border-radius: 9px; background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .add .current { font-weight: 600; color: light-dark(#248a3d, #30d158); background: rgb(52 199 89 / 0.15); }
  .add .outdated { color: var(--accent); }
  .add .unreadable { color: light-dark(#ff3b30, #ff453a); }
  .remove { position: absolute; right: 6px; top: 6px; padding: 2px 6px; border-radius: 5px; font-size: 10.5px; color: var(--dim); opacity: 0; }
  .tile:hover .remove, .remove:focus-visible { opacity: 1; }
  .remove:hover { background: var(--line); }
  .more { display: flex; gap: 8px; padding: 12px 0 10px; }
  .said { padding: 0 0 10px; font-size: 11px; user-select: text; }
  .foot { margin: -12px 10px 20px; font-size: 11px; }
  .status + .foot { margin-top: 8px; }
  .plain, select { height: 24px; padding: 0 10px; border: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.08); }
  .plain:disabled { opacity: 0.45; }
  .plain:focus-visible { outline: 2px solid var(--accent); }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  input { appearance: none; position: relative; flex: none; width: 38px; height: 22px; margin: 0 6px 0 0; border-radius: 11px; background: light-dark(rgb(0 0 0 / 0.16), rgb(255 255 255 / 0.2)); transition: background 0.15s; }
  input::after { content: ""; position: absolute; left: 1px; top: 1px; width: 20px; height: 20px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgb(0 0 0 / 0.25); transition: translate 0.15s; }
  input:checked { background: var(--accent); }
  input:checked::after { translate: 16px 0; }
  .guide { display: block; margin: 0 0 0 auto; font-size: 11px; color: var(--accent); }
  .guide:hover { text-decoration: underline; }
</style>
