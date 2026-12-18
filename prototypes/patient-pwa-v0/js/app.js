(() => {
  "use strict";

  const D = window.CIMHANS;
  const C = D.clinic;
  const view = document.getElementById("view");

  /* ================= Storage ================= */
  const KEY = "cimhans.v1";
  const blank = () => ({ appts: [], moods: {}, milestones: {}, profile: {} });
  let store;
  try { store = Object.assign(blank(), JSON.parse(localStorage.getItem(KEY)) || {}); }
  catch { store = blank(); }
  const save = () => localStorage.setItem(KEY, JSON.stringify(store));

  /* ================= Helpers ================= */
  const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const $ = (sel, root = view) => root.querySelector(sel);
  const $$ = (sel, root = view) => [...root.querySelectorAll(sel)];

  function toast(msg) {
    const t = document.getElementById("toast");
    t.textContent = msg;
    t.classList.add("show");
    clearTimeout(toast._t);
    toast._t = setTimeout(() => t.classList.remove("show"), 2600);
  }

  // Current time in India, whatever the device's time zone.
  function nowIST() {
    const d = new Date();
    return new Date(d.getTime() + (d.getTimezoneOffset() + 330) * 60000);
  }
  const ymd = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  const parseYmd = (s) => { const [y, m, d] = s.split("-").map(Number); return new Date(y, m - 1, d); };
  const fmtHour = (h) => `${((h + 11) % 12) + 1}:00 ${h < 12 ? "AM" : "PM"}`;
  const fmtDate = (s, opts = { weekday: "short", day: "numeric", month: "short" }) => parseYmd(s).toLocaleDateString("en-IN", opts);
  const DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

  function openStatus() {
    const n = nowIST();
    const h = C.hours[n.getDay()];
    const hr = n.getHours() + n.getMinutes() / 60;
    if (h && hr >= h[0] && hr < h[1]) return { open: true, text: `Open now · until ${fmtHour(h[1])}` };
    // Find the next opening time.
    for (let i = 0; i < 8; i++) {
      const day = (n.getDay() + i) % 7;
      const dh = C.hours[day];
      if (!dh) continue;
      if (i === 0 && hr >= dh[0]) continue;
      const when = i === 0 ? "today" : i === 1 ? "tomorrow" : DAYS[day];
      return { open: false, text: `Closed · opens ${when} at ${fmtHour(dh[0])}` };
    }
    return { open: false, text: "Closed" };
  }

  function slotsFor(dateStr) {
    const d = parseYmd(dateStr);
    const h = C.hours[d.getDay()];
    if (!h) return [];
    const n = nowIST();
    const isToday = dateStr === ymd(n);
    const out = [];
    for (let x = h[0]; x < h[1]; x++) {
      out.push({ hour: x, label: fmtHour(x), past: isToday && x <= n.getHours() });
    }
    return out;
  }

  const ICONS = {
    child: '<svg viewBox="0 0 24 24"><circle cx="12" cy="6" r="3"/><path d="M6 21v-3a6 6 0 0 1 12 0v3M9 13l-3-2M15 13l3-2"/></svg>',
    mind: '<svg viewBox="0 0 24 24"><path d="M12 20c-4 0-7-3-7-7 0-3 2-6 5-7a5 5 0 0 1 9 3c1 1 1 3 0 4 0 4-3 7-7 7z"/><path d="M12 9v6M9 12h6"/></svg>',
    book: '<svg viewBox="0 0 24 24"><path d="M4 5a2 2 0 0 1 2-2h13v16H6a2 2 0 0 0-2 2z"/><path d="M4 19V5M9 7h6"/></svg>',
    heart: '<svg viewBox="0 0 24 24"><path d="M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.5-7 10-7 10z"/></svg>',
    phone: '<svg viewBox="0 0 24 24"><path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2"/></svg>',
    map: '<svg viewBox="0 0 24 24"><path d="M12 21s-7-6-7-11a7 7 0 0 1 14 0c0 5-7 11-7 11z"/><circle cx="12" cy="10" r="2.5"/></svg>',
    video: '<svg viewBox="0 0 24 24"><rect x="3" y="6" width="13" height="12" rx="2"/><path d="m16 10 5-3v10l-5-3"/></svg>',
    info: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/></svg>',
  };

  /* ================= Views ================= */

  function homeView() {
    const st = openStatus();
    const today = ymd(nowIST());
    const todayMood = store.moods[today];
    const upcoming = store.appts.filter((a) => a.date >= today).sort((a, b) => (a.date + a.hour).localeCompare(b.date + b.hour))[0];

    return `
      <section class="hero">
        <h1>Care for every mind, at every age.</h1>
        <p>Child development, therapy and memory care in Nizampet, Hyderabad — in person or online.</p>
        <div class="btn-row">
          <a class="btn" href="#/book">Book a session</a>
          <a class="btn ghost" href="tel:${C.phone}">Call clinic</a>
        </div>
      </section>

      <div class="quick">
        <a href="tel:${C.phone}">${ICONS.phone}Call</a>
        <a href="${C.mapsUrl}" target="_blank" rel="noopener">${ICONS.map}Directions</a>
        <a href="#/book?mode=online">${ICONS.video}Online</a>
        <a href="#/about">${ICONS.info}About</a>
      </div>

      <div class="card status-row">
        <div>
          <span class="badge ${st.open ? "open" : "closed"}">${st.open ? "Open" : "Closed"}</span>
          <div class="small muted" style="margin-top:4px">${esc(st.text)}</div>
        </div>
        <a href="#/about" class="small">All hours</a>
      </div>

      ${upcoming ? `
        <div class="card">
          <div class="division-label">Your next request</div>
          <h3 style="margin-top:6px">${esc(upcoming.service)}</h3>
          <p class="small muted" style="margin:0">${fmtDate(upcoming.date)} · ${fmtHour(upcoming.hour)} · ${upcoming.mode === "online" ? "Online" : "In clinic"}</p>
          <span class="badge pending" style="margin-top:8px">Waiting for clinic to confirm</span>
        </div>` : ""}

      <div class="card">
        <h3>How are you feeling today?</h3>
        <div class="mini-mood">
          ${D.moods.map((m) => `<button data-mood="${m.v}" aria-label="${m.label}" aria-pressed="${todayMood?.mood === m.v}">${m.emoji}</button>`).join("")}
        </div>
        <p class="small muted" style="margin:8px 0 0">${todayMood ? "Logged today. Tap to change, or open Track for more." : "A quick check-in. Stays private on this phone."}</p>
      </div>

      <div class="section-title"><h2>Our services</h2><a href="#/services">See all</a></div>
      <div class="division-grid">
        ${D.divisions.map((d) => `
          <a class="division tone-${d.color}" href="#/services?d=${d.id}">
            <div class="icon">${ICONS[d.icon]}</div>
            <h3>${esc(d.title)}</h3>
            <div class="small muted">${d.services.length} services</div>
          </a>`).join("")}
      </div>

      <div class="section-title"><h2>For parents</h2></div>
      <a class="card" href="#/track?tab=milestones" style="display:block;text-decoration:none;color:inherit">
        <h3>Is my child on track?</h3>
        <p class="small muted" style="margin:0">Check common milestones from 2 months to 5 years. Early support makes a big difference.</p>
      </a>

      <div class="section-title"><h2>Feeling overwhelmed?</h2></div>
      <a class="card" href="#/tools" style="display:block;text-decoration:none;color:inherit">
        <h3>Try a 1-minute breathing exercise</h3>
        <p class="small muted" style="margin:0">Guided breathing and a grounding exercise for anxious moments.</p>
      </a>
    `;
  }

  function bindHome() {
    $$("[data-mood]").forEach((b) => b.addEventListener("click", () => {
      const today = ymd(nowIST());
      store.moods[today] = Object.assign({ feelings: [], sleep: null, note: "" }, store.moods[today], { mood: Number(b.dataset.mood), at: Date.now() });
      save();
      toast("Mood saved");
      render();
    }));
  }

  /* ---------- Services ---------- */
  function servicesView(q) {
    const active = q.get("d") || "all";
    return `
      <h1>Services</h1>
      <p class="muted">Four divisions, one multidisciplinary team.</p>
      <input class="search" id="svc-search" type="search" placeholder="Search e.g. speech, anxiety, dementia" aria-label="Search services" />
      <div class="tabs" role="toolbar" aria-label="Filter by division">
        <button class="chip" data-div="all" aria-pressed="${active === "all"}">All</button>
        ${D.divisions.map((d) => `<button class="chip" data-div="${d.id}" aria-pressed="${active === d.id}">${esc(d.title)}</button>`).join("")}
      </div>
      <div id="svc-list"></div>
      <p id="svc-empty" class="muted" hidden>No services match. Try another word, or <a href="tel:${C.phone}">call us</a> and we'll guide you.</p>
    `;
  }

  function bindServices(q) {
    let div = q.get("d") || "all";
    const list = $("#svc-list");
    const search = $("#svc-search");

    function draw() {
      const term = search.value.trim().toLowerCase();
      let html = "";
      let count = 0;
      D.divisions.filter((d) => div === "all" || d.id === div).forEach((d) => {
        const matches = d.services.filter((s) => !term || [s.name, s.desc, ...s.points].join(" ").toLowerCase().includes(term));
        if (!matches.length) return;
        html += `<div class="card tone-${d.color}" style="box-shadow:none"><h2>${esc(d.title)}</h2><p class="small" style="margin:0">${esc(d.summary)}</p></div>`;
        matches.forEach((s) => {
          count++;
          const bookable = d.id === "child" || d.id === "psych";
          html += `
            <details class="svc" ${term ? "open" : ""}>
              <summary><strong>${esc(s.name)}</strong><span>${esc(s.desc)}</span></summary>
              <div class="body">
                <div class="division-label" style="margin-bottom:6px">Helps with</div>
                <ul>${s.points.map((p) => `<li>${esc(p)}</li>`).join("")}</ul>
                ${bookable
                  ? `<a class="btn block" href="#/book?service=${encodeURIComponent(s.name)}">Book this</a>`
                  : `<a class="btn ghost block" href="tel:${C.phone}">Call to enquire</a>`}
              </div>
            </details>`;
        });
      });
      list.innerHTML = html;
      $("#svc-empty").hidden = count > 0;
    }

    $$("[data-div]").forEach((b) => b.addEventListener("click", () => {
      div = b.dataset.div;
      $$("[data-div]").forEach((x) => x.setAttribute("aria-pressed", x === b));
      draw();
    }));
    search.addEventListener("input", draw);
    draw();
  }

  /* ---------- Booking ---------- */
  const bookable = () => D.divisions.filter((d) => d.id === "child" || d.id === "psych");

  function bookView(q) {
    const preService = q.get("service") || "";
    const preMode = q.get("mode") === "online" ? "online" : "clinic";
    const p = store.profile;
    const n = nowIST();
    const minDate = ymd(n);
    const max = new Date(n); max.setDate(max.getDate() + 60);

    const today = ymd(n);
    const mine = store.appts.slice().sort((a, b) => (b.date + b.hour).localeCompare(a.date + a.hour));

    return `
      <h1>Book a session</h1>
      <p class="muted">Send a request and the clinic will call you to confirm the time. No payment needed now.</p>

      <form id="book" class="card" novalidate>
        <div class="field">
          <span class="label">Who is the session for?</span>
          <div class="chips" data-group="who">
            ${["Myself", "My child", "Family member", "Couple"].map((w, i) => `<button type="button" class="chip" data-val="${w}" aria-pressed="${i === 0}">${w}</button>`).join("")}
          </div>
        </div>

        <div class="field">
          <label for="service">What would you like help with?</label>
          <select id="service" required>
            <option value="">Choose a service</option>
            <option value="Not sure – please advise"${preService === "Not sure – please advise" ? " selected" : ""}>Not sure – please advise me</option>
            ${bookable().map((d) => `<optgroup label="${esc(d.title)}">${d.services.map((s) => `<option${s.name === preService ? " selected" : ""}>${esc(s.name)}</option>`).join("")}</optgroup>`).join("")}
          </select>
          <div class="error" data-err="service" hidden>Please choose a service, or pick “Not sure”.</div>
        </div>

        <div class="field">
          <span class="label">How would you like to meet?</span>
          <div class="seg" data-group="mode">
            <button type="button" class="chip" data-val="clinic" aria-pressed="${preMode === "clinic"}">In clinic</button>
            <button type="button" class="chip" data-val="online" aria-pressed="${preMode === "online"}">Online</button>
          </div>
        </div>

        <div class="field">
          <label for="date">Preferred date</label>
          <input id="date" type="date" min="${minDate}" max="${ymd(max)}" required />
          <div class="hint">Open Mon–Sat. Closed on Sundays.</div>
          <div class="error" data-err="date" hidden></div>
        </div>

        <div class="field" id="slot-field" hidden>
          <span class="label">Preferred time</span>
          <div class="slot-grid" id="slots"></div>
          <div class="error" data-err="slot" hidden>Please choose a time.</div>
        </div>

        <div class="field">
          <label for="name">Your name</label>
          <input id="name" type="text" autocomplete="name" value="${esc(p.name)}" required />
          <div class="error" data-err="name" hidden>Please enter your name.</div>
        </div>

        <div class="field">
          <label for="phone">Mobile number</label>
          <input id="phone" type="tel" inputmode="numeric" autocomplete="tel" placeholder="10-digit mobile" value="${esc(p.phone)}" required />
          <div class="error" data-err="phone" hidden>Please enter a valid 10-digit mobile number.</div>
        </div>

        <div class="field" id="child-field" hidden>
          <label for="child">Child's name and age</label>
          <input id="child" type="text" placeholder="e.g. Aarav, 4 years" />
        </div>

        <div class="field">
          <label for="lang">Preferred language</label>
          <select id="lang">${C.languages.map((l) => `<option${l === p.lang ? " selected" : ""}>${l}</option>`).join("")}</select>
        </div>

        <div class="field">
          <label for="notes">Anything you'd like us to know? <span class="muted">(optional)</span></label>
          <textarea id="notes" placeholder="A few words about what's going on. Share only what you're comfortable with."></textarea>
        </div>

        <button class="btn block" type="submit">Send request</button>
        <p class="small muted" style="margin:10px 0 0">Your details are saved only on this phone until you send them to the clinic in the next step.</p>
      </form>

      ${mine.length ? `
        <div class="section-title"><h2>My requests</h2></div>
        <div class="card">
          ${mine.map((a) => `
            <div class="appt">
              <div>
                <strong>${esc(a.service)}</strong>
                <div class="small muted">${fmtDate(a.date)} · ${fmtHour(a.hour)} · ${a.mode === "online" ? "Online" : "In clinic"}${a.child ? " · " + esc(a.child) : ""}</div>
                <span class="badge ${a.date < today ? "closed" : "pending"}" style="margin-top:6px">${a.date < today ? "Past" : "Awaiting confirmation"}</span>
              </div>
              <div style="text-align:right">
                <button class="link-btn" data-resend="${a.id}" style="color:var(--brand)">Send again</button><br />
                <button class="link-btn" data-cancel="${a.id}">Remove</button>
              </div>
            </div>`).join("")}
        </div>` : ""}
    `;
  }

  function requestMessage(a) {
    return [
      "Hello CIMHANS, I'd like to book a session.",
      `Service: ${a.service}`,
      `For: ${a.who}${a.child ? " (" + a.child + ")" : ""}`,
      `Mode: ${a.mode === "online" ? "Online" : "In clinic"}`,
      `Preferred: ${fmtDate(a.date, { weekday: "long", day: "numeric", month: "long" })}, ${fmtHour(a.hour)}`,
      `Language: ${a.lang}`,
      `Name: ${a.name}`,
      `Mobile: ${a.phone}`,
      a.notes ? `Note: ${a.notes}` : "",
    ].filter(Boolean).join("\n");
  }

  function sentView(a) {
    const msg = encodeURIComponent(requestMessage(a));
    const digits = C.phone.replace(/\D/g, "");
    return `
      <div class="card" style="text-align:center">
        <div style="font-size:2.6rem">✅</div>
        <h1>Almost done</h1>
        <p class="muted">Send your request to the clinic so they can confirm your slot.</p>
        <div class="card" style="text-align:left;box-shadow:none;background:var(--bg)">
          <strong>${esc(a.service)}</strong>
          <div class="small muted">${fmtDate(a.date, { weekday: "long", day: "numeric", month: "long" })} · ${fmtHour(a.hour)} · ${a.mode === "online" ? "Online" : "In clinic"}</div>
        </div>
        <div class="btn-row" style="flex-direction:column">
          <a class="btn" href="https://wa.me/${digits}?text=${msg}" target="_blank" rel="noopener">Send on WhatsApp</a>
          <a class="btn ghost" href="sms:${C.phone}?&body=${msg}">Send as SMS</a>
          <a class="btn ghost" href="mailto:${C.email}?subject=${encodeURIComponent("Appointment request – " + a.service)}&body=${msg}">Send by email</a>
          <a class="btn ghost" href="tel:${C.phone}">Call ${C.phoneDisplay}</a>
        </div>
        <p class="small muted" style="margin-top:12px">The clinic confirms every booking by phone. Fees and session length are shared when they call.</p>
        <a href="#/home">Back to home</a>
      </div>`;
  }

  function bindBook() {
    const form = $("#book");
    const state = {
      who: $('[data-group="who"] [aria-pressed="true"]').dataset.val,
      mode: $('[data-group="mode"] [aria-pressed="true"]').dataset.val,
      hour: null,
    };

    $$("[data-group]").forEach((g) => g.addEventListener("click", (e) => {
      const b = e.target.closest("[data-val]");
      if (!b) return;
      $$("[data-val]", g).forEach((x) => x.setAttribute("aria-pressed", x === b));
      state[g.dataset.group] = b.dataset.val;
      if (g.dataset.group === "who") $("#child-field").hidden = state.who !== "My child";
    }));

    const date = $("#date");
    date.addEventListener("change", () => {
      state.hour = null;
      const err = $('[data-err="date"]');
      err.hidden = true;
      $("#slot-field").hidden = true;
      if (!date.value) return;
      const slots = slotsFor(date.value);
      if (!slots.length) { err.textContent = "The clinic is closed on Sundays. Please pick another day."; err.hidden = false; return; }
      if (slots.every((s) => s.past)) { err.textContent = "No times left today. Please pick another day."; err.hidden = false; return; }
      $("#slots").innerHTML = slots.map((s) => `<button type="button" class="chip" data-hour="${s.hour}" aria-pressed="false"${s.past ? " disabled" : ""}>${s.label}</button>`).join("");
      $("#slot-field").hidden = false;
    });

    $("#slots").addEventListener("click", (e) => {
      const b = e.target.closest("[data-hour]");
      if (!b || b.disabled) return;
      $$("[data-hour]").forEach((x) => x.setAttribute("aria-pressed", x === b));
      state.hour = Number(b.dataset.hour);
      $('[data-err="slot"]').hidden = true;
    });

    form.addEventListener("submit", (e) => {
      e.preventDefault();
      const v = {
        service: $("#service").value,
        name: $("#name").value.trim(),
        phone: $("#phone").value.replace(/\D/g, "").replace(/^(91|0)(?=\d{10}$)/, ""),
      };
      const errs = {
        service: !v.service,
        name: !v.name,
        phone: !/^[6-9]\d{9}$/.test(v.phone),
        date: !date.value || !slotsFor(date.value).some((s) => !s.past),
        slot: date.value && state.hour === null,
      };
      Object.entries(errs).forEach(([k, bad]) => {
        const el = $(`[data-err="${k}"]`);
        if (k === "date" && bad) {
          el.textContent = !date.value ? "Please choose a date."
            : !slotsFor(date.value).length ? "The clinic is closed on Sundays. Please pick another day."
            : "No times left today. Please pick another day.";
        }
        el.hidden = !bad;
      });
      const first = Object.keys(errs).find((k) => errs[k]);
      if (first) { $(`[data-err="${first}"]`)?.parentElement.scrollIntoView({ behavior: "smooth", block: "center" }); return; }

      const appt = {
        id: Date.now().toString(36),
        ...v,
        who: state.who,
        mode: state.mode,
        date: date.value,
        hour: state.hour,
        child: state.who === "My child" ? $("#child").value.trim() : "",
        lang: $("#lang").value,
        notes: $("#notes").value.trim(),
        created: Date.now(),
      };
      store.appts.push(appt);
      store.profile = { name: v.name, phone: v.phone, lang: appt.lang };
      save();
      view.innerHTML = sentView(appt);
      window.scrollTo(0, 0);
    });

    $$("[data-cancel]").forEach((b) => b.addEventListener("click", () => {
      if (!confirm("Remove this request from your phone? If you already sent it, please also call the clinic to cancel.")) return;
      store.appts = store.appts.filter((a) => a.id !== b.dataset.cancel);
      save();
      render();
    }));
    $$("[data-resend]").forEach((b) => b.addEventListener("click", () => {
      const a = store.appts.find((x) => x.id === b.dataset.resend);
      if (a) { view.innerHTML = sentView(a); window.scrollTo(0, 0); }
    }));
  }

  /* ---------- Tracker ---------- */
  function trackView(q) {
    const tab = q.get("tab") === "milestones" ? "milestones" : "mood";
    return `
      <h1>Track</h1>
      <div class="seg" style="margin-bottom:16px" role="tablist">
        <a class="chip" href="#/track" role="tab" aria-selected="${tab === "mood"}" aria-pressed="${tab === "mood"}">My mood</a>
        <a class="chip" href="#/track?tab=milestones" role="tab" aria-selected="${tab === "milestones"}" aria-pressed="${tab === "milestones"}">Child milestones</a>
      </div>
      ${tab === "mood" ? moodView() : milestoneView(q)}
    `;
  }

  function moodSeries(days) {
    const n = nowIST();
    const out = [];
    for (let i = days - 1; i >= 0; i--) {
      const d = new Date(n); d.setDate(d.getDate() - i);
      const k = ymd(d);
      out.push({ k, d, e: store.moods[k] });
    }
    return out;
  }

  function streak() {
    let s = 0;
    const d = nowIST();
    if (!store.moods[ymd(d)]) d.setDate(d.getDate() - 1);
    while (store.moods[ymd(d)]) { s++; d.setDate(d.getDate() - 1); }
    return s;
  }

  function chartSvg(series) {
    const W = 340, H = 150, padL = 26, padR = 8, padT = 10, padB = 24;
    const step = (W - padL - padR) / (series.length - 1);
    const y = (v) => padT + (5 - v) * ((H - padT - padB) / 4);
    let path = "", dots = "", started = false;
    series.forEach((p, i) => {
      const x = padL + i * step;
      if (p.e) {
        path += `${started ? "L" : "M"}${x.toFixed(1)},${y(p.e.mood).toFixed(1)}`;
        started = true;
        dots += `<circle cx="${x.toFixed(1)}" cy="${y(p.e.mood).toFixed(1)}" r="4" fill="#1f6f6b"><title>${p.d.toLocaleDateString("en-IN", { day: "numeric", month: "short" })}: ${D.moods[p.e.mood - 1].label}</title></circle>`;
      } else started = false;
    });
    const grid = [1, 2, 3, 4, 5].map((v) => `<line x1="${padL}" x2="${W - padR}" y1="${y(v)}" y2="${y(v)}" stroke="#e7e0d4" stroke-width="1"/><text x="${padL - 6}" y="${y(v) + 5}" font-size="13" text-anchor="end">${D.moods[v - 1].emoji}</text>`).join("");
    const labels = series.map((p, i) => (i % 3 === series.length % 3 || i === series.length - 1)
      ? `<text x="${padL + i * step}" y="${H - 6}" font-size="10" fill="#5d6b69" text-anchor="middle">${p.d.getDate()}</text>` : "").join("");
    return `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Mood over the last ${series.length} days">${grid}<path d="${path}" fill="none" stroke="#1f6f6b" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>${dots}${labels}</svg>`;
  }

  function moodView() {
    const today = ymd(nowIST());
    const e = store.moods[today] || { mood: null, feelings: [], sleep: 7, note: "" };
    const series = moodSeries(14);
    const week = moodSeries(7).filter((p) => p.e);
    const avg = week.length ? (week.reduce((s, p) => s + p.e.mood, 0) / week.length) : null;
    const history = Object.entries(store.moods).sort((a, b) => b[0].localeCompare(a[0])).slice(0, 14);

    return `
      <form id="mood" class="card">
        <h2>Today</h2>
        <div class="field">
          <span class="label">Overall mood</span>
          <div class="mood-pick">
            ${D.moods.map((m) => `<button type="button" data-m="${m.v}" aria-pressed="${e.mood === m.v}"><span>${m.emoji}</span><span>${m.label}</span></button>`).join("")}
          </div>
        </div>
        <div class="field">
          <span class="label">Feelings <span class="muted small">(pick any)</span></span>
          <div class="chips" id="feelings">
            ${D.feelings.map((f) => `<button type="button" class="chip" data-f="${f}" aria-pressed="${e.feelings.includes(f)}">${f}</button>`).join("")}
          </div>
        </div>
        <div class="field">
          <label for="sleep">Sleep last night: <b id="sleep-v">${e.sleep ?? 7}</b> hours</label>
          <input class="range" id="sleep" type="range" min="0" max="12" step="0.5" value="${e.sleep ?? 7}" />
        </div>
        <div class="field">
          <label for="mnote">Note <span class="muted small">(optional)</span></label>
          <textarea id="mnote" placeholder="What happened today? What helped?">${esc(e.note)}</textarea>
        </div>
        <button class="btn block" type="submit">Save today</button>
      </form>

      <div class="stats">
        <div class="stat"><b>${streak()}</b><span>day streak</span></div>
        <div class="stat"><b>${avg ? D.moods[Math.round(avg) - 1].emoji : "–"}</b><span>7-day average</span></div>
        <div class="stat"><b>${Object.keys(store.moods).length}</b><span>check-ins</span></div>
      </div>

      <div class="card chart">
        <h3>Last 14 days</h3>
        ${Object.keys(store.moods).length ? chartSvg(series) : `<p class="muted small" style="margin:0">Your mood chart will appear after your first check-in.</p>`}
      </div>

      ${history.length ? `
        <div class="card">
          <div class="status-row" style="margin-bottom:4px">
            <h3 style="margin:0">Recent entries</h3>
            <button class="link-btn" id="share" style="color:var(--brand)">Copy for my therapist</button>
          </div>
          ${history.map(([k, h]) => `
            <div class="entry">
              <div class="e">${D.moods[h.mood - 1]?.emoji ?? ""}</div>
              <div style="flex:1">
                <strong>${fmtDate(k)}</strong>
                <div class="small muted">${[D.moods[h.mood - 1]?.label, h.feelings?.join(", "), h.sleep != null ? h.sleep + "h sleep" : ""].filter(Boolean).map(esc).join(" · ")}</div>
                ${h.note ? `<div class="small">${esc(h.note)}</div>` : ""}
              </div>
              <button class="link-btn" data-del="${k}" aria-label="Delete entry for ${fmtDate(k)}">Delete</button>
            </div>`).join("")}
        </div>` : ""}

      ${avg !== null && avg < 2.5 && week.length >= 3 ? `
        <div class="alert">
          <strong>Your mood has been low this week.</strong>
          <p style="margin:6px 0 10px">Talking to someone can help. Our psychologists are here for you, in person or online.</p>
          <div class="btn-row"><a class="btn" href="#/book?service=Individual%20Therapy%20%26%20Counselling">Book a session</a><a class="btn ghost" href="#/help">Get help now</a></div>
        </div>` : ""}

      <p class="small muted">Your check-ins are stored only on this device. They are not sent to the clinic unless you share them.</p>
    `;
  }

  function bindMood() {
    const today = ymd(nowIST());
    const draft = Object.assign({ mood: null, feelings: [], sleep: 7, note: "" }, store.moods[today]);
    draft.feelings = [...draft.feelings];

    $$("[data-m]").forEach((b) => b.addEventListener("click", () => {
      draft.mood = Number(b.dataset.m);
      $$("[data-m]").forEach((x) => x.setAttribute("aria-pressed", x === b));
    }));
    $$("[data-f]").forEach((b) => b.addEventListener("click", () => {
      const f = b.dataset.f;
      const i = draft.feelings.indexOf(f);
      if (i >= 0) draft.feelings.splice(i, 1); else draft.feelings.push(f);
      b.setAttribute("aria-pressed", i < 0);
    }));
    const sleep = $("#sleep");
    sleep.addEventListener("input", () => { $("#sleep-v").textContent = sleep.value; });

    $("#mood").addEventListener("submit", (e) => {
      e.preventDefault();
      if (!draft.mood) { toast("Pick a mood first"); return; }
      store.moods[today] = { ...draft, sleep: Number(sleep.value), note: $("#mnote").value.trim(), at: Date.now() };
      save();
      toast("Check-in saved");
      render();
    });

    $$("[data-del]").forEach((b) => b.addEventListener("click", () => {
      if (!confirm("Delete this entry?")) return;
      delete store.moods[b.dataset.del];
      save();
      render();
    }));

    $("#share")?.addEventListener("click", async () => {
      const lines = Object.entries(store.moods).sort((a, b) => a[0].localeCompare(b[0])).slice(-30)
        .map(([k, h]) => `${k}: ${D.moods[h.mood - 1]?.label}${h.feelings?.length ? " (" + h.feelings.join(", ") + ")" : ""}${h.sleep != null ? ", sleep " + h.sleep + "h" : ""}${h.note ? " – " + h.note : ""}`);
      const text = "My mood log (last 30 entries)\n" + lines.join("\n");
      try { await navigator.clipboard.writeText(text); toast("Copied. Paste it in a message to your therapist."); }
      catch { prompt("Copy your mood log:", text); }
    });
  }

  function milestoneView(q) {
    const idx = Math.min(Math.max(Number(q.get("age") ?? 3) || 0, 0), D.milestones.length - 1);
    const band = D.milestones[idx];
    const done = store.milestones[band.age] || [];
    const missing = band.items.length - done.length;

    return `
      <p class="muted">Pick your child's age to see milestones most children reach by then. Tick what your child does.</p>
      <div class="milestone-age" role="toolbar" aria-label="Child's age">
        ${D.milestones.map((m, i) => `<a class="chip${i === idx ? " on" : ""}" href="#/track?tab=milestones&age=${i}" style="white-space:nowrap">${m.age}</a>`).join("")}
      </div>
      <div class="card">
        <h2>By ${band.age}</h2>
        ${band.items.map((it, i) => `
          <label class="check"><input type="checkbox" data-ms="${i}" ${done.includes(i) ? "checked" : ""} /><span>${esc(it)}</span></label>`).join("")}
      </div>
      <div class="card" id="ms-result">${milestoneResult(missing)}</div>
      <p class="small muted">This checklist is a guide, not a diagnosis. Every child develops at their own pace — if you're worried about anything, trust your instinct and talk to us.</p>
    `;
  }

  function milestoneResult(missing) {
    return missing === 0
      ? `<h3>Looking good 🌱</h3><p class="small" style="margin:0">Your child is doing all of these. Keep playing, talking and reading together.</p>`
      : `<h3>${missing} not yet ticked</h3>
         <p class="small">If your child isn't doing ${missing === 1 ? "this" : "these"} yet, an early check can help. Early intervention works best when it starts early.</p>
         <a class="btn block" href="#/book?service=${encodeURIComponent("Early Intervention (0–6 years)")}">Book a developmental check</a>`;
  }

  function bindMilestones(q) {
    const idx = Math.min(Math.max(Number(q.get("age") ?? 3) || 0, 0), D.milestones.length - 1);
    const band = D.milestones[idx];
    $$("[data-ms]").forEach((c) => c.addEventListener("change", () => {
      const done = $$("[data-ms]").filter((x) => x.checked).map((x) => Number(x.dataset.ms));
      store.milestones[band.age] = done;
      save();
      $("#ms-result").innerHTML = milestoneResult(band.items.length - done.length);
    }));
    const bar = $(".milestone-age"), on = $(".milestone-age .on");
    if (bar && on) bar.scrollLeft = on.offsetLeft - bar.offsetLeft - (bar.clientWidth - on.offsetWidth) / 2;
  }

  /* ---------- Calm tools ---------- */
  function toolsView() {
    return `
      <h1>Calm corner</h1>
      <p class="muted">Short exercises for stressful moments. Use them anywhere, any time.</p>

      <div class="card">
        <h2>Box breathing</h2>
        <p class="small muted">Breathe in, hold, out and hold — four counts each. Try four rounds.</p>
        <div class="breath-wrap"><div class="breath" id="breath">Ready<small>Tap start</small></div></div>
        <button class="btn block" id="breath-btn">Start</button>
      </div>

      <div class="card">
        <h2>5-4-3-2-1 grounding</h2>
        <p class="small muted">When thoughts are racing, bring yourself back to the present using your senses.</p>
        <div class="ground-step" id="ground"></div>
        <div class="btn-row" style="margin-top:12px">
          <button class="btn ghost" id="g-back">Back</button>
          <button class="btn" id="g-next">Next</button>
        </div>
      </div>

      <a class="card" href="#/help" style="display:block;text-decoration:none;color:inherit">
        <h3>Need to talk to someone now?</h3>
        <p class="small muted" style="margin:0">See helplines and how to reach the clinic.</p>
      </a>
    `;
  }

  let breathTimer = null;
  function stopBreath() { clearTimeout(breathTimer); breathTimer = null; }

  function bindTools() {
    const el = $("#breath");
    const btn = $("#breath-btn");
    const phases = [["Breathe in", true], ["Hold", true], ["Breathe out", false], ["Hold", false]];

    btn.addEventListener("click", () => {
      if (breathTimer) {
        stopBreath();
        el.classList.remove("grow");
        el.innerHTML = "Ready<small>Tap start</small>";
        btn.textContent = "Start";
        return;
      }
      btn.textContent = "Stop";
      let phase = 0, count = 4, round = 1;
      const tick = () => {
        const [label, big] = phases[phase];
        el.classList.toggle("grow", big);
        el.innerHTML = `${label}<small>${count} · round ${round} of 4</small>`;
        count--;
        if (count === 0) {
          count = 4; phase = (phase + 1) % 4;
          if (phase === 0) round++;
          if (round > 4) {
            breathTimer = setTimeout(() => {
              stopBreath();
              el.classList.remove("grow");
              el.innerHTML = "Well done<small>Notice how you feel</small>";
              btn.textContent = "Start again";
            }, 1000);
            return;
          }
        }
        breathTimer = setTimeout(tick, 1000);
      };
      tick();
    });

    const steps = [
      [5, "things you can see", "Look around. Name them slowly, out loud or in your head."],
      [4, "things you can touch", "Your clothes, the chair, the floor under your feet."],
      [3, "things you can hear", "Near and far. Traffic, a fan, your own breath."],
      [2, "things you can smell", "Or two smells you like, if nothing is nearby."],
      [1, "thing you can taste", "Or take one slow sip of water."],
    ];
    let g = 0;
    const draw = () => {
      if (g === steps.length) {
        $("#ground").innerHTML = `<b>✓</b>You're here, in this moment. Take one more slow breath.`;
        $("#g-next").textContent = "Start again";
      } else {
        const [n, what, tip] = steps[g];
        $("#ground").innerHTML = `<b>${n}</b>${what}<div class="small muted">${tip}</div>`;
        $("#g-next").textContent = "Next";
      }
      $("#g-back").disabled = g === 0;
    };
    $("#g-next").addEventListener("click", () => { g = g === steps.length ? 0 : g + 1; draw(); });
    $("#g-back").addEventListener("click", () => { if (g > 0) { g--; draw(); } });
    draw();
  }

  /* ---------- Help ---------- */
  function helpView() {
    return `
      <h1>Get help now</h1>
      <div class="alert">
        <strong>If you or someone else is in immediate danger, call 112.</strong>
        <p style="margin:6px 0 0">If you are thinking about harming yourself, please reach out right now — you don't have to go through this alone.</p>
      </div>
      <div class="card">
        <h2>Free helplines (India)</h2>
        ${D.helplines.map((h) => `
          <div class="helpline">
            <div><strong>${esc(h.number)}</strong><div class="small muted">${esc(h.name)}</div></div>
            <a class="btn ${h.tel === "112" ? "danger" : ""}" href="tel:${h.tel}">Call</a>
          </div>`).join("")}
      </div>
      <div class="card">
        <h2>Reach CIMHANS</h2>
        <p class="small muted">${esc(openStatus().text)}. We are an outpatient clinic and cannot provide emergency care.</p>
        <div class="btn-row">
          <a class="btn" href="tel:${C.phone}">Call clinic</a>
          <a class="btn ghost" href="#/tools">Calming exercises</a>
        </div>
      </div>
    `;
  }

  /* ---------- About ---------- */
  function aboutView() {
    const todayIdx = nowIST().getDay();
    return `
      <h1>About CIMHANS</h1>
      <p class="muted">${esc(C.fullName)} · since ${C.founded}</p>
      <div class="card tone-sun" style="box-shadow:none">
        <div class="division-label">Our mission</div>
        <p style="margin:6px 0 0;font-size:1.05rem">“${esc(C.mission)}”</p>
      </div>

      <div class="card">
        <h2>Hours</h2>
        <dl class="kv">
          ${C.hoursText.map(([d, t], i) => {
            const isToday = (i === 0 && todayIdx >= 1 && todayIdx <= 5) || (i === 1 && todayIdx === 6) || (i === 2 && todayIdx === 0);
            return `<dt${isToday ? ' style="color:var(--ink);font-weight:700"' : ""}>${d}</dt><dd${isToday ? ' style="font-weight:700"' : ""}>${t}</dd>`;
          }).join("")}
        </dl>
        <p class="small muted" style="margin:10px 0 0">In-person and online sessions in ${C.languages.join(", ")}.</p>
      </div>

      <div class="card">
        <h2>Visit us</h2>
        <p>${esc(C.address)}</p>
        <div class="btn-row">
          <a class="btn" href="${C.mapsUrl}" target="_blank" rel="noopener">Open in Maps</a>
          <a class="btn ghost" href="tel:${C.phone}">${C.phoneDisplay}</a>
        </div>
        <p class="small" style="margin:12px 0 0"><a href="mailto:${C.email}">${C.email}</a> · <a href="${C.website}" target="_blank" rel="noopener">cimhans.com</a></p>
      </div>

      <div class="card">
        <h2>Leadership</h2>
        ${D.leaders.map((l) => `<div class="person"><strong>${esc(l.name)}</strong><div class="small" style="color:var(--brand);font-weight:600">${esc(l.role)}</div><p class="small muted" style="margin:4px 0 0">${esc(l.bio)}</p></div>`).join("")}
      </div>

      <div class="card">
        <h2>Our team</h2>
        <p class="small muted">A multidisciplinary team offering evidence-based, neurodiversity-affirming care.</p>
        <div class="chips">${D.teamRoles.map((r) => `<span class="chip" style="cursor:default">${esc(r)}</span>`).join("")}</div>
      </div>

      <div class="card">
        <h2>Your privacy</h2>
        <p class="small muted">Mood check-ins, milestones and booking details are stored only on this device. Nothing is sent to anyone unless you choose to send it.</p>
        <button class="btn ghost block" id="wipe">Delete all my data from this device</button>
      </div>
    `;
  }

  function bindAbout() {
    $("#wipe").addEventListener("click", () => {
      if (!confirm("Delete all mood check-ins, milestones and booking requests from this device? This cannot be undone.")) return;
      store = blank();
      save();
      toast("All data deleted");
      render();
    });
  }

  /* ================= Router ================= */
  const routes = {
    home: [homeView, bindHome],
    services: [servicesView, bindServices],
    book: [bookView, bindBook],
    track: [trackView, (q) => (q.get("tab") === "milestones" ? bindMilestones(q) : bindMood())],
    tools: [toolsView, bindTools],
    help: [helpView, () => {}],
    about: [aboutView, bindAbout],
  };
  const tabFor = { help: "tools", about: "home" };

  let lastRoute = null;
  function render() {
    stopBreath();
    const raw = location.hash.replace(/^#\/?/, "") || "home";
    const [name, qs] = raw.split("?");
    const route = routes[name] ? name : "home";
    const q = new URLSearchParams(qs || "");
    const [viewFn, bind] = routes[route];
    view.innerHTML = viewFn(q);
    bind(q);
    document.querySelectorAll(".tabbar a").forEach((a) => {
      const on = a.dataset.tab === (tabFor[route] || route);
      a.classList.toggle("active", on);
      if (on) a.setAttribute("aria-current", "page"); else a.removeAttribute("aria-current");
    });
    if (route !== lastRoute) { window.scrollTo(0, 0); view.focus({ preventScroll: true }); }
    lastRoute = route;
  }

  window.addEventListener("hashchange", render);
  render();

  if ("serviceWorker" in navigator && location.protocol !== "file:") {
    navigator.serviceWorker.register("sw.js").catch(() => {});
  }
})();
