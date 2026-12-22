<!-- Arc's profile dialogs, at the Mac's sizes and always dark: Create a new Profile, Which Spaces should use this Profile?
     and Change <space>'s Profile (NewProfileDialog.swift, ProfileDialogs.swift). -->
<script lang="ts">
  import { halves, t } from "./l10n";
  import type { Command, Profile, ProfileDialogState, Space } from "./host";
  import Icon from "./Icon.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";

  let { asked, spaces, profiles, send }: { asked: ProfileDialogState; spaces: Space[]; profiles: Profile[]; send: (c: Command) => void } = $props();
  const space = $derived(spaces.find((s) => s.id === asked.space));
  // svelte-ignore state_referenced_locally
  let step = $state<"change" | "name" | "spaces">(asked.change ? "change" : "name");
  let name = $state("");
  // svelte-ignore state_referenced_locally
  let ticked = $state<string[]>(asked.space ? [asked.space] : []);
  // svelte-ignore state_referenced_locally
  let choice = $state<string | undefined | null>(space?.profile);
  let choosing = $state(false);
  const chosen = $derived(choice === null ? t("New Profile") : (profiles.find((p) => p.id === choice) ?? profiles[0])?.name ?? t("Default"));
  const ready = $derived(step !== "name" || !!name.trim());
  const cancel = () => send({ do: "profileDialog", on: false });
  const back = () => { if (choosing) choosing = false; else if (step === "spaces") step = "name"; else cancel(); };
  function next() {
    if (!ready || choosing) return;
    if (step === "name") step = "spaces";
    else if (step === "spaces") send({ do: "newProfile", title: name.trim(), ids: ticked });
    else if (choice === null) step = "name";
    else if (!space || choice === space.profile) cancel();
    else send({ do: "setProfile", id: space.id, ...(choice ? { title: choice } : {}) });
  }
  const pick = (id: string | undefined | null) => { choice = id; choosing = false; };
  const toggle = (id: string) => (ticked = ticked.includes(id) ? ticked.filter((t) => t !== id) : [...ticked, id]);
  function key(event: KeyboardEvent) {
    if (event.isComposing || event.ctrlKey || event.altKey || event.shiftKey || event.metaKey || (event.key !== "Enter" && event.key !== "Escape")) return;
    event.preventDefault();
    event.stopPropagation();
    if (event.key === "Enter") next(); else back();
  }
  const focus = (node: HTMLElement): void => node.focus();
  const title = $derived(step === "name" ? t("Create a new Profile") : step === "spaces" ? t("Which Spaces should use this Profile?") : t("Change %@’s Profile", space?.title));
</script>

{#snippet face(badge: boolean)}
  <svg class="avatar" width="62" height="62" viewBox="0 0 61 61" fill="none" aria-hidden="true">
    <circle cx="30.5" cy="30.5" r="30" stroke="#6262a3" stroke-opacity="0.45" stroke-dasharray="2 2" />
    <circle cx="30.5" cy="30.5" r="27" fill="#30305d" /><circle cx="30.5" cy="30.5" r="25.5" stroke="#6262a3" stroke-width="3" />
    <g fill="#c4c4dc"><rect x="21.500" y="18.500" width="4.500" height="13" rx="2.250" /><rect x="35" y="18.500" width="4.500" height="13" rx="2.250" /></g>
    <path d="M17.500 38.500q13 12 26 0" stroke="#c4c4dc" stroke-width="4.500" stroke-linecap="round" />
    {#if badge}<circle cx="53.500" cy="53.500" r="8.500" fill="#5da642" /><circle cx="53.500" cy="53.500" r="7.750" stroke="#161c2f" stroke-width="1.500" /><path d="M53.500 49.700v7.600M49.700 53.500h7.600" stroke="#fff" stroke-width="2" stroke-linecap="round" />{/if}
  </svg>
{/snippet}
{#snippet button(label: string, badge: string, style: string, run: () => void, off = false)}
  <button class={["press", style]} disabled={off} aria-label={label} onclick={run}>{label}<kbd>{#if badge === "↩"}<svg width="15" height="11" viewBox="0 0 15 11" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M13.500 1v3.500a2 2 0 0 1-2 2H2M4.700 3.700 1.800 6.500l2.900 2.800" /></svg>{:else}{badge}{/if}</kbd></button>
{/snippet}

<svelte:window onkeydowncapture={key} />
<div class="veil" role="presentation">
  <div class={["card", step]} role="dialog" aria-modal="true" aria-label={title} tabindex="-1" {@attach focus}>
    {#if step === "change" && space}
      <div class="tile"><span><SpaceIcon icon={space.emoji || space.symbol || space.image ? space : { emoji: "🌱" }} size={26} picture={34} /></span>
        <svg width="23" height="23" viewBox="0 0 23 23" fill="none" aria-hidden="true"><circle cx="11.500" cy="11.500" r="11.500" fill="#30305d" /><circle cx="11.500" cy="11.500" r="10.750" stroke="#6262a3" stroke-width="1.500" />
          <g fill="#c4c4dc"><rect x="7.750" y="6.500" width="2" height="5" rx="1" /><rect x="13.250" y="6.500" width="2" height="5" rx="1" /></g><path d="M6.500 14q5 5 10 0" stroke="#c4c4dc" stroke-width="2" stroke-linecap="round" /><circle cx="11.500" cy="11.500" r="10.500" stroke="#161c2f" stroke-width="2" /></svg></div>
      <h2>{halves("Change %@ Profile")[0]}<b>{t("%@’s", space.title)}</b>{halves("Change %@ Profile")[1]}</h2>
      <p>{t("Each Profile has different browser data, so you might get logged out of some websites, see different Favorites up top, or need to re-install extensions.")}</p>
      <div class="which"><span>{halves("%@ Profile")[0]}<b>{t("%@’s", space.title)}</b>{halves("%@ Profile")[1]}</span>
        <div class="pick"><button class="pill" aria-haspopup="menu" aria-expanded={choosing} onclick={() => (choosing = !choosing)}><i><Icon name="chevron" size={8} line={2} /></i>{chosen}</button>
          {#if choosing}<div class="menu" role="menu">
            {#each profiles as p (p.id ?? "")}<button role="menuitem" onclick={() => pick(p.id)}>{p.name}</button>{/each}<hr /><button role="menuitem" onclick={() => pick(null)}>{t("New Profile")}</button></div>{/if}</div></div>
      <footer>{@render button(t("Cancel"), t("ESC"), "secondary", cancel)}{@render button(t("Change Profile"), "↩", "accent", next)}</footer>
    {:else if step === "name"}
      {@render face(true)}
      <h2 class="strong">{t("Create a new Profile")}</h2>
      <p>{t("Profiles make your Spaces truly separate — with their own history, saved passwords, extensions, and other browsing data. No more flipping between work and personal accounts!")}</p>
      <label for="profile-name">{t("What do you want to call this Profile?")}</label>
      <input id="profile-name" bind:value={name} placeholder={t("Personal")} spellcheck="false" autocomplete="off" {@attach focus} />
      <small><svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="currentColor" stroke-width="1.300" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1.200 6a4.800 4.800 0 0 1 8.700-2.800M10.800 6a4.800 4.800 0 0 1-8.700 2.800M10 1v2.300H7.700M2 11V8.700h2.300M6 3.800V6l1.500 1" /></svg><span>{asked.note[0]}<b>{asked.note[1]}</b>{asked.note[2]}</span></small>
      <footer>{@render button(t("Cancel"), t("ESC"), "secondary", cancel)}{@render button(t("Next"), "↩", "primary", next, !ready)}</footer>
    {:else}
      {@render face(true)}
      <h2 class="strong">{t("Which Spaces should use this Profile?")}</h2>
      <p>{t("These Spaces will start fresh in your brand new Profile — so you’ll have to log back in to websites, re-save your passwords, add extensions, etc. You can always switch back to your previous Profile though if you forgot something!")}</p>
      <div class="spaces">
        {#each spaces as s (s.id)}{const on = $derived(ticked.includes(s.id))}
          <button class="choice" role="checkbox" aria-checked={on} aria-label={s.title} onclick={() => toggle(s.id)}>
            <i><span style:background={s.palette.ground}></span>{#if s.palette.grain}<span style:background-image="url(./grain/{s.palette.grain.texture}.png)" style:background-size="96px" style:opacity={s.palette.grain.opacity} style:mix-blend-mode={s.palette.grain.blend}></span>{/if}</i>
            <span class={["tick", { on }]}>{#if on}<svg width="8" height="7" viewBox="0 0 8 7" fill="none" stroke="#062a1e" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round"><path d="M1 3.700 3 5.700 7 1.200" /></svg>{/if}</span>
            <span class="name">{#if s.emoji || s.symbol || s.image}<SpaceIcon icon={s} size={10} />{/if}<em>{s.title}</em></span>
          </button>{/each}
      </div>
      <footer>{@render button(t("Back"), t("ESC"), "secondary", back)}{@render button(t("Create Profile"), "↩", "accent", next)}</footer>
    {/if}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 12; display: grid; place-items: center; overflow: auto; background: light-dark(rgb(0 0 0 / 0.2), rgb(0 0 0 / 0.4)); animation: veil 0.2s ease-out; }
  .card { color-scheme: dark; position: relative; display: flow-root; box-sizing: border-box; width: 450px; max-width: 100vw; padding: 0 38.500px; border-radius: 16px; outline: 0; background: #161c2f; box-shadow: 0 16px 60px rgb(0 0 0 / 0.4), inset 0 0 0 1px rgb(255 255 255 / 0.2); animation: drop 0.2s ease-out; }
  .name.card { height: 426px; }
  .spaces.card { height: 506px; }
  .change.card { height: 338px; }
  @keyframes veil { from { opacity: 0; } }
  @keyframes drop { from { opacity: 0; transform: translateY(-8px); } }
  .avatar { display: block; width: 61px; height: 61px; margin-top: 38.500px; overflow: visible; }
  h2 { margin: 19px 0 0; font-size: 17.500px; line-height: 21px; font-weight: 400; color: #fff; }
  h2.strong, h2 b { font-weight: 600; }
  .change h2 { margin-top: 17px; }
  p { width: 375.500px; margin: 12px 0 0; font-size: 14px; line-height: 17.700px; color: #b8b9c4; }
  label { display: block; margin-top: 20px; font-size: 14px; line-height: 17px; color: #b8b9c4; }
  input { box-sizing: border-box; width: 100%; height: 49px; margin-top: 7px; padding: 0 12.500px; border: 1px solid #23293b; border-radius: 8px; outline: 0; font: 14px var(--font); color: #fff; background: none; user-select: text; }
  input::placeholder { color: #9699a1; opacity: 1; }
  small { display: flex; align-items: center; gap: 4px; margin-top: 4px; font-size: 11px; line-height: 14px; color: #8f929e; }
  footer { position: absolute; right: 38.500px; bottom: 28px; display: flex; gap: 7px; }
  .name footer { gap: 8.500px; }
  .press { display: flex; align-items: center; gap: 9px; box-sizing: border-box; height: 37px; padding: 0 11px 0 11.500px; border: 1px solid #6362a9; border-radius: 8px; font-size: 13px; font-weight: 500; white-space: nowrap; color: #ebebef; background-color: #302f60; }
  .secondary:hover { background-color: #454470; }
  .primary { background-color: #3b3c8f; }
  .primary:disabled { border-color: transparent; color: #5b5c7f; background-color: #1c1d4c; }
  .accent { color: #fff; border-color: #5b61fd; background-color: #3239fb; box-shadow: 0 1.500px 0 #2c3475; }
  .accent:hover { background-color: #2d33e2; }
  .primary:hover:not(:disabled) { background-color: #353681; }
  kbd { display: grid; place-items: center; box-sizing: border-box; min-width: 35px; height: 20px; border: 1px solid transparent; border-radius: 5px; font: 700 11px/1 var(--font); color: #b7b7dd; background: #4e4c77; }
  :is(.accent, .primary) kbd { min-width: 28px; }
  .primary kbd { background: #4e4c9a; }
  .primary:disabled kbd { color: #5f6193; background: #222469; }
  .accent kbd { color: #ededff; border-color: #6b71fe; background: #464dfb; }
  div.spaces:not(.card) { display: flex; align-items: flex-start; gap: 13px; height: 155px; margin: 14px -38.500px 0; padding: 0 38.500px; overflow: auto hidden; scrollbar-width: none; }
  .choice { flex: none; display: flex; flex-direction: column; align-items: center; gap: 14.500px; width: 63px; }
  .choice i { width: 63px; height: 95px; border-radius: 12px; position: relative; isolation: isolate; overflow: hidden; }
  .choice i::after { content: ""; position: absolute; inset: 0; border: 1px solid rgb(255 255 255 / 0.3); border-radius: inherit; }
  .choice i span { position: absolute; inset: 0; }
  .tick { display: grid; place-items: center; box-sizing: border-box; width: 16px; height: 16px; border: 1.500px solid #5b616f; border-radius: 50%; }
  .tick.on { border: 0; background: #007c00; }
  .choice .name { display: flex; align-items: center; justify-content: center; gap: 3px; width: 76px; font-size: 12px; line-height: 15px; color: #c8cad2; white-space: nowrap; }
  em { overflow: hidden; text-overflow: ellipsis; font-style: normal; }
  .tile { position: relative; width: 68px; height: 68px; margin-top: 38px; }
  .tile > span { display: grid; place-items: center; width: 62px; height: 62px; border-radius: 14px; font-size: 30px; line-height: 1; color: #fff; background: #4049dc; }
  .tile > svg { position: absolute; right: 0; bottom: 0; }
  .which { display: flex; align-items: center; gap: 6px; margin-top: 8px; font-size: 14px; color: #dbdcdf; }
  .pick { position: relative; }
  .pill { display: flex; align-items: center; gap: 5px; height: 27px; padding: 0 8px; border-radius: 4px; font-size: 14px; color: #bec0f3; background: #2e36e7; }
  .pill i { display: grid; place-items: center; width: 14px; height: 14px; border-radius: 50%; color: #2e36e7; background: #bec0f3; }
  .menu { position: absolute; z-index: 1; top: calc(100% + 4px); left: 0; min-width: 160px; padding: 5px; border-radius: 10px; font-size: 13px; color: #ececec; background: rgb(40 40 42 / 0.98); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px rgb(255 255 255 / 0.2); }
  .menu button { display: block; width: 100%; height: 24px; padding: 0 9px; border-radius: 5px; text-align: left; white-space: nowrap; }
  .menu button:hover, .menu button:focus-visible { color: #fff; background: #2f6fe0; outline: 0; }
  .menu hr { height: 1px; margin: 5px 9px; border: 0; background: rgb(255 255 255 / 0.13); }
  .choice:focus-visible i, .pill:focus-visible, .press:focus-visible { outline: 2px solid #8f94ff; outline-offset: 1px; }
  @media (prefers-reduced-motion: reduce) { .veil, .card { animation: none; } }
</style>
