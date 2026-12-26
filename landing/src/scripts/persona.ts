// Persona pages (redesign phase 7). Every number shown is real or not shown: /stats, /options and /highlights from the
// public landing API, and the teacher-demand endpoint on the teacher page. Every call fails soft and shares the
// 429 back-off of api.ts.
import { makeApi } from './api';

type Lv = { id: string | number; name_ar: string; name_en: string; courses?: number };
// key: the subject's demand key (edu_subjects key, GET /options), null when the category has none
type Subj = Lv & { key?: string | null; levels?: Lv[] };
// a real school subject (GET /options study_subjects): one per subject, the delivery modes and stages / grades of
// its public courses (stage_id / grade_id null = a whole stage / no target)
type Scope = { stage_id: number | null; grade_id: number | null; modes: string[] };
type Study = Lv & { key: string; modes?: string[]; scopes?: Scope[] };
type Plural = { one: string; two: string; few: string; many: string; other: string };
type Course = {
  id: number;
  title: string;
  title_en?: string | null;
  image: string | null;
  teacher: string | null;
  rating: number | null;
  students: number;
  mode: string;
  price?: number | null;
  currency?: string | null;
  lessons?: number | null;
  badge?: string | null;
};
type Grade = Lv & { number?: number };
type Stage = Lv & { grades?: Grade[]; contact_only?: boolean };
type Opts = { subjects?: Subj[]; study_subjects?: Study[]; stages?: Stage[] };
// a course's open package on /match (D-3103): public fields only. day 0..6 = Monday..Sunday, start 'HH:MM' platform
// wall time; mode live | recorded | in_person; place center | home | agreed; time_mode fixed | slots | agreed
type PackTime = { day: number; start: string };
type Pack = {
  id: number;
  name?: string | null;
  group_type?: string | null;
  mode?: string | null;
  place?: string | null;
  time_mode?: string | null;
  times?: PackTime[] | null;
  weekly_sessions?: number | null;
  sessions_count?: number | null;
  session_minutes?: number | null;
  price?: number | null;
  currency?: string | null;
  seats_left?: number | null;
};
type Row = {
  id: number;
  title: string;
  title_en?: string | null;
  price?: number | null;
  currency?: string | null;
  teacher?: string | null;
  packages?: Pack[] | null;
  packages_total?: number | null;
  // every package of the course is full (B-LANDING-COURSE): the head says «مكتملة» instead of a price
  sold_out?: boolean | null;
};
type PkDict = {
  list: string;
  book: string;
  all: string;
  from: string;
  free: string;
  fromFree: string;
  full: string;
  failed: string;
  again: string;
  unnamed: string;
  unnamedGroup: string;
  unnamedIndividual: string;
  unnamedRecorded: string;
  group: string;
  individual: string;
  online: string;
  recorded: string;
  places: Record<string, string>;
  pickFromTeacher: string;
  proposeTimes: string;
  teacherSets: string;
  seatsLeft: Plural;
};
type Tch = { name?: string; first_name?: string; subject_ar?: string; subject_en?: string; years?: number | null; avatar_url?: string | null };
type Review = { name: string; stars: number; text: string; lang: string; kind: string; course: string | null; teacher: string | null };
type Demand = {
  available?: boolean;
  waiting_students?: number | null;
  booked_classes_30d?: number | null;
  groups_waiting?: number | null;
};

const root = document.getElementById('pp-main') as HTMLElement | null;
if (root) init(root);

function init(root: HTMLElement) {
  const lang = root.dataset.lang === 'en' ? 'en' : 'ar';
  const who = root.dataset.who || 'student';
  const app = root.dataset.app || '/app';
  const demandUrl = root.dataset.demand || '';
  const { getJson, waitMs } = makeApi(root.dataset.api || '');
  const demandApi = makeApi('');
  // the product's digits (D-2857): personas.ts `locale` / `moneyLocale`, so a product may write Arabic-Indic digits
  const fmt = new Intl.NumberFormat(root.dataset.locale || (lang === 'ar' ? 'ar-u-nu-latn' : 'en'));
  const plural = new Intl.PluralRules(lang);
  const dict = JSON.parse(root.dataset.dict || '{}') as {
    courses: Plural;
    show: { live: string; students: Plural; rating: string; online: string; center: string };
    stars: string;
    demand: { waiting: string; booked: string; groups: string };
    teachers: Plural;
    result: string;
    modes: Record<string, string>;
    noMatch?: string;
    wholeStage: string;
    more?: string;
    years?: string;
    view?: string;
    empty?: string;
    pk?: PkDict;
  };
  const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const $ = <T extends HTMLElement>(id: string) => document.getElementById(id) as T | null;
  const h = <K extends keyof HTMLElementTagNameMap>(tag: K, cls?: string, text?: string) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  };
  const name = (x: Lv) => (lang === 'ar' ? x.name_ar : x.name_en) || x.name_ar || x.name_en || '';
  const approx = (n: unknown): string => {
    if (typeof n !== 'number' || !isFinite(n) || n <= 0) return '';
    if (n < 10) return fmt.format(n);
    const mag = Math.pow(10, Math.floor(Math.log10(n)) - (n >= 100 ? 1 : 0));
    return fmt.format(Math.floor(n / mag) * mag) + '+';
  };
  const num = (n: unknown) => (typeof n === 'number' && isFinite(n) && n >= 0 ? n : null);

  // ---- numbers: the course count in the hero pill and the stats band
  const live = $('pp-live');
  const liveT = $('pp-live-t');
  const statsSec = $('pp-stats');
  const paintStats = (s: Record<string, number> | null) => {
    if (!s) return;
    const c = num(s.courses);
    if (live && liveT && c && c > 0) {
      // the number is its own LTR island, so '60+' never turns into '+60' in Arabic
      const forms = c < 10 ? dict.courses[plural.select(c) as keyof Plural] : dict.courses.other;
      const [pre, post] = dict.show.live.replace('{courses}', forms).split('{n}');
      liveT.textContent = '';
      if (post === undefined) liveT.textContent = pre; // "one course" has no number in it
      else liveT.append(pre, h('bdi', 'pp-num-ltr', c < 10 ? fmt.format(c) : approx(c)), post);
      live.hidden = false;
    }
    if (!statsSec) return;
    let any = false;
    statsSec.querySelectorAll<HTMLElement>('[data-stat]').forEach((b) => {
      const v = approx(s[b.dataset.stat || '']);
      b.textContent = v;
      (b.parentElement as HTMLElement).hidden = !v;
      any = any || !!v;
    });
    statsSec.hidden = !any;
  };
  getJson<Record<string, number>>('/stats').then(paintStats);

  // ---- options: the study finder (main page, student, parent), subject chips (teacher), the subjects marquee
  const chipsWrap = $('pp-chips-wrap');
  const chips = $('pp-chips');
  // the main page's button keeps the id the landing editor looks for (content/landing-content.js)
  const go = $<HTMLAnchorElement>('pp-go') || $<HTMLAnchorElement>('pp-find-go');
  let subjects: Subj[] = [];
  let studies: Study[] = [];
  let picked = '';

  // roving arrows inside a radio group (wired once per group; the chips repaint)
  const wired = new WeakSet<HTMLElement>();
  const arrows = (group: HTMLElement) => {
    if (wired.has(group)) return;
    wired.add(group);
    group.addEventListener('keydown', (e: KeyboardEvent) => {
      if (!['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown'].includes(e.key)) return;
      const all = Array.from(group.querySelectorAll<HTMLButtonElement>('[role=radio]'));
      const i = all.indexOf(document.activeElement as HTMLButtonElement);
      if (i < 0) return;
      e.preventDefault();
      const fwd = e.key === 'ArrowDown' || e.key === (lang === 'ar' ? 'ArrowLeft' : 'ArrowRight');
      const n = all[(i + (fwd ? 1 : -1) + all.length) % all.length];
      n.focus();
      n.click();
    });
  };
  // one radio group of chips: `sel` is checked; a tap checks the chip and calls onPick with its id
  const radios = (group: HTMLElement, items: { id: string; label: string }[], sel: string, onPick: (id: string) => void) => {
    group.textContent = '';
    items.forEach((it) => {
      const b = h('button', 'pp-chip m-jelly', it.label);
      b.type = 'button';
      b.setAttribute('role', 'radio');
      b.setAttribute('aria-checked', String(it.id === sel));
      b.dataset.id = it.id;
      b.addEventListener('click', () => {
        group.querySelectorAll('[role=radio]').forEach((x) => x.setAttribute('aria-checked', String(x === b)));
        onPick(it.id);
      });
      group.append(b);
    });
    arrows(group);
  };

  // teacher: the subject chips of the demand card
  const paintChips = (items: Lv[], onPick: (id: string) => void) => {
    if (!chips || !chipsWrap || !items.length) return;
    picked = String(items[0].id);
    radios(chips, items.map((it) => ({ id: String(it.id), label: name(it) })), picked, (id) => {
      picked = id;
      onPick(id);
    });
    chipsWrap.hidden = false;
  };

  const res = $('pp-res');
  const resT = $('pp-res-t');
  const resSubj = $('pp-res-subj');
  const resAll = $<HTMLAnchorElement>('pp-res-all');
  const explore = (p: Record<string, string>) => {
    const u = new URLSearchParams(p);
    u.set('lang', lang);
    return `${app}/explore?${u.toString()}`;
  };
  // one course for a student: the app's explore entry opens the student's course page with its booking (a guest
  // too, signing in only to book), never /courses/<id>, which opens the course's own settings for its teacher
  const courseHref = (id: number) => explore({ course: String(id) });
  $('pp-res-change')?.addEventListener('click', () => {
    if (res) res.hidden = true;
    document.querySelector<HTMLButtonElement>('#book [aria-checked=true]')?.focus();
  });

  // teacher: the demand card
  const card = $('pp-demand');
  const dK = $('pp-demand-k');
  const dT = $('pp-demand-t');
  const dStats = $('pp-dstats');
  const dNote = $('pp-dnote');
  const form = $('book');
  const joinTitle = dT?.textContent || '';
  let dReq = 0;
  const demand = async (subjectId: string): Promise<boolean> => {
    if (!demandUrl || !card || !dStats) return false;
    const id = ++dReq;
    const key = subjects.find((s) => String(s.id) === subjectId)?.key;
    if (!key) return false;
    const p = new URLSearchParams({ subject: key });
    const d = await demandApi.getJson<Demand>(`${demandUrl}?${p.toString()}`);
    if (id !== dReq) return false;
    const rows: [number | null, string, string][] = d && d.available === true
      ? [
          [num(d.waiting_students), dict.demand.waiting, 'a'],
          [num(d.booked_classes_30d), dict.demand.booked, 'b'],
          [num(d.groups_waiting), dict.demand.groups, 'c'],
        ]
      : [];
    const shown = rows.filter((r) => r[0] != null);
    dStats.textContent = '';
    if (!shown.length) {
      dStats.hidden = true;
      if (dNote) dNote.hidden = true;
      if (dK) dK.hidden = true;
      if (dT) dT.textContent = joinTitle;
      return false;
    }
    shown.forEach(([n, label, c]) => {
      const s = h('span', `pp-dstat pp-dstat--${c}`);
      s.setAttribute('role', 'listitem');
      s.append(h('b', '', fmt.format(n as number)), h('span', '', label));
      dStats.append(s);
    });
    const subj = subjects.find((s) => String(s.id) === subjectId);
    if (dT && subj) dT.textContent = name(subj);
    if (dK) dK.hidden = false;
    dStats.hidden = false;
    if (dNote) dNote.hidden = false;
    card.classList.remove('pp-in');
    void card.offsetWidth;
    card.classList.add('pp-in');
    return true;
  };

  const covers = 7;
  // the Arabic riyal sign is «ر.س»: Intl writes it with a full stop after it, which reads as the end of a sentence
  const money = (n: unknown, cur?: string | null) => {
    if (typeof n !== 'number' || !isFinite(n) || n <= 0) return '';
    try {
      return new Intl.NumberFormat(lang === 'ar' ? root.dataset.moneyLocale || 'ar-SA-u-nu-latn' : 'en', {
        style: 'currency',
        currency: cur || 'SAR',
        maximumFractionDigits: 0,
      }).format(n).replace('ر.س.', 'ر.س');
    } catch {
      return fmt.format(n);
    }
  };
  // the days and time of a package's weekly times, in the platform's wall time as the server sent them (never
  // converted): «الأحد والثلاثاء ٥:٠٠ م»; several start times give one group per time
  const dayFmt = new Intl.DateTimeFormat(root.dataset.locale || lang, { weekday: 'long', timeZone: 'UTC' });
  const timeFmt = new Intl.DateTimeFormat(root.dataset.locale || lang, { hour: 'numeric', minute: '2-digit', timeZone: 'UTC' });
  const listFmt = typeof Intl.ListFormat === 'function' ? new Intl.ListFormat(lang, { type: 'conjunction' }) : null;
  const weekLine = (times: PackTime[]): string => {
    const byStart = new Map<string, number[]>();
    times.forEach((x) => {
      const d = Number(x && x.day);
      const st = x && typeof x.start === 'string' ? x.start : '';
      if (!Number.isInteger(d) || d < 0 || d > 6 || !/^\d{1,2}:\d{2}$/.test(st)) return;
      const days = byStart.get(st) || [];
      if (!days.includes(d)) days.push(d);
      byStart.set(st, days);
    });
    const week = (d: number) => (d + 1) % 7; // the Saudi week starts on Sunday
    return Array.from(byStart.entries())
      .sort((x, y) => x[0].localeCompare(y[0]))
      .map(([st, days]) => {
        // 2024-01-01 was a Monday, so day d (0 = Monday) is 2024-01-(1 + d)
        const names = days.sort((x, y) => week(x) - week(y)).map((d) => dayFmt.format(new Date(Date.UTC(2024, 0, 1 + d))));
        const [hh, mm] = st.split(':').map(Number);
        const at = timeFmt.format(new Date(Date.UTC(2024, 0, 1, hh, mm)));
        return `${listFmt ? listFmt.format(names) : names.join(', ')} ${at}`;
      })
      .join(lang === 'ar' ? '، ' : '; ');
  };
  const packTimes = (k: Pack, pk: PkDict): string => {
    if (k.mode === 'recorded') return '';
    const group = k.group_type === 'group';
    if (!group && k.time_mode === 'slots') return pk.pickFromTeacher;
    if (!group && k.time_mode === 'agreed') return pk.proposeTimes;
    const line = Array.isArray(k.times) ? weekLine(k.times) : '';
    return line || (group || k.time_mode === 'fixed' ? pk.teacherSets : '');
  };
  const packWhere = (k: Pack, pk: PkDict): string =>
    k.mode === 'live' ? pk.online : k.mode === 'in_person' ? pk.places[k.place || ''] || dict.modes.in_person || '' : '';
  const packChips = (k: Pack, pk: PkDict): string[] => {
    if (k.mode === 'recorded') return [pk.recorded];
    const type = k.group_type === 'group' ? pk.group : k.group_type === 'individual' ? pk.individual : '';
    return [type, packWhere(k, pk)].filter(Boolean);
  };
  // a package its teacher never named: what it is («باقة جماعية · أونلاين»), never the course title of the head above it
  const packUnnamed = (k: Pack, pk: PkDict): string => {
    if (k.mode === 'recorded') return pk.unnamedRecorded;
    const type = k.group_type === 'group' ? pk.unnamedGroup : k.group_type === 'individual' ? pk.unnamedIndividual : pk.unnamed;
    return [type, packWhere(k, pk)].filter(Boolean).join(' · ');
  };
  const plain = (forms: Plural, n: number) =>
    (forms[plural.select(n) as keyof Plural] || forms.other).replace('{n}', fmt.format(n));
  const PACKS = 4;
  // one row of a course's packages: name, chips, times, price, «احجز» -> that package's booking in the app (D-3104)
  const packRow = (r: Row, k: Pack, pk: PkDict) => {
    const li = h('li');
    const a = h('a', 'pp-pk');
    a.href = explore({ course: String(r.id), package: String(k.id) });
    const tx = h('span', 'pp-pk__tx');
    // the name is an inline dir="auto" island, so a Latin name on an Arabic page keeps the row's alignment
    const nm = h('span', 'pp-pk__n');
    const named = (k.name || '').trim();
    const nmText = h('bdi', '', named || packUnnamed(k, pk));
    nmText.dir = 'auto';
    nm.append(nmText);
    tx.append(nm);
    const cs = named ? packChips(k, pk) : []; // an unnamed package's name already says them
    const seats = num(k.seats_left);
    // a group's last few seats are worth saying; a one-to-one package has one seat by nature
    const few = k.group_type === 'group' && k.mode !== 'recorded' && seats != null && seats > 0 && seats <= 5;
    if (cs.length || few) {
      const chipsEl = h('span', 'pp-pk__c');
      cs.forEach((c) => chipsEl.append(h('span', 'pp-pk__chip', c)));
      if (few) chipsEl.append(h('span', 'pp-pk__chip is-seats', plain(pk.seatsLeft, seats as number)));
      tx.append(chipsEl);
    }
    const when = packTimes(k, pk);
    if (when) tx.append(h('span', 'pp-pk__w', when));
    const e = h('span', 'pp-pk__e');
    // a free package says so; a price the server did not send says nothing
    const pr = k.price === 0 ? pk.free : money(k.price, k.currency || r.currency);
    if (pr) e.append(h('b', 'pp-crow__p', pr));
    e.append(h('span', 'pp-pk__go', pk.book));
    a.append(tx, e);
    li.append(a);
    return li;
  };
  // the matching courses: one block per course. Its head (title, teacher, «من X») opens the course's student page in
  // the app to choose a package there; under it the course's open packages, each opening its own booking (D-3103).
  // A course with no packages, or an older server's answer (no `packages` key), keeps the single row.
  const paintRows = (ul: HTMLElement, list: Row[]) => {
    ul.textContent = '';
    const pk = dict.pk;
    list.forEach((r) => {
      const packs = pk && Array.isArray(r.packages) ? r.packages.filter((k) => k && k.id != null) : [];
      const li = h('li', packs.length ? 'pp-cblk' : undefined);
      const a = h('a', 'pp-crow');
      a.href = courseHref(r.id);
      const tt = h('span', 'pp-crow__tt');
      tt.append(h('span', `pp-crow__th pp-cv${r.id % covers}`));
      const t = h('span', 'pp-crow__t', (lang === 'en' && r.title_en) || r.title);
      t.dir = 'auto';
      const tx = h('span', 'pp-crow__tx');
      tx.append(t);
      if (r.teacher) {
        const s = h('span', 'pp-crow__s', r.teacher);
        s.dir = 'auto';
        tx.append(s);
      }
      tt.append(tx);
      const e = h('span', 'pp-crow__e');
      const shown = packs.slice(0, PACKS);
      const total = num(r.packages_total) ?? packs.length;
      if (r.sold_out && pk) {
        // every package is full: a quiet «مكتملة» instead of a price, the head still opens the course
        e.append(h('span', 'pp-crow__full', pk.full));
      } else {
        // the head follows the cheapest package listed under it (a free one included), «من X» when there are several
        const priced = shown.filter((k) => typeof k.price === 'number' && isFinite(k.price) && k.price >= 0);
        const low = priced.length ? priced.reduce((x, y) => ((y.price as number) < (x.price as number) ? y : x)) : null;
        const several = pk && total > 1;
        let pr = '';
        if (low && low.price === 0 && pk) pr = several ? pk.fromFree : pk.free;
        else {
          const m = money(low ? low.price : r.price, (low && low.currency) || r.currency);
          pr = m && several && low ? pk.from.replace('{p}', m) : m;
        }
        if (pr) e.append(h('b', 'pp-crow__p', pr));
      }
      if (dict.view) e.append(h('span', 'pp-crow__go', dict.view));
      a.append(tt, e);
      li.append(a);
      if (packs.length && pk) {
        const pl = h('ul', 'pp-pks');
        pl.setAttribute('aria-label', `${pk.list}: ${t.textContent}`);
        shown.forEach((k) => pl.append(packRow(r, k, pk)));
        li.append(pl);
        if (total > PACKS) {
          const more = h('a', 'pp-pk__all', pk.all);
          more.href = courseHref(r.id);
          li.append(more);
        }
      }
      ul.append(li);
    });
    ul.hidden = !list.length;
  };

  // ---- the study finder. A subject is one real school subject (/options study_subjects: one per subject, however
  // many teachers teach it); its chips follow the chosen stage / grade (null grade = the whole stage), its mode chips
  // the delivery modes its courses really have there; the button lists the matching courses (/match subject_key).
  const MODES = ['online', 'in_person'];
  const inScope = (sc: Scope, stage: number | null, grade: number | null) =>
    stage == null || (sc.stage_id === stage && (grade == null || sc.grade_id === grade || sc.grade_id == null));
  const scopesOf = (s: Study, stage: number | null, grade: number | null) =>
    Array.isArray(s.scopes) ? s.scopes.filter((sc) => inScope(sc, stage, grade)) : null;
  const studiesFor = (stage: number | null, grade: number | null) =>
    studies.filter((s) => {
      const sc = scopesOf(s, stage, grade);
      return sc ? sc.length > 0 : stage == null; // an older server: no scopes, the subject is offered without a grade
    });
  const modesOf = (s: Study | null, stage: number | null, grade: number | null): string[] => {
    if (!s) return MODES;
    const sc = scopesOf(s, stage, grade);
    const got = new Set<string>();
    (sc || [{ modes: s.modes || MODES }]).forEach((x) => (x.modes || []).forEach((m) => got.add(m)));
    const out = MODES.filter((m) => got.has(m));
    return out.length ? out : MODES;
  };
  const matchQuery = (subj: Study | null, delivery: string, stage: number | null, grade: number | null) => {
    const q = new URLSearchParams();
    if (subj) {
      if (subj.key.startsWith('cat:')) q.set('subject', subj.key.slice(4));
      else q.set('subject_key', subj.key);
    }
    if (delivery) q.set('delivery', delivery);
    if (stage != null) q.set('stage_id', String(stage));
    if (grade != null) q.set('grade_id', String(grade));
    return q.toString();
  };
  const SHOWN = 8;

  // main page (D-3106: «طالب» selected), student, parent: stage chips -> grade chips (+ the whole stage) -> subject chips
  // -> mode chips -> the courses card
  const stageFlow = (stages: Stage[]): boolean => {
    const sw = $('pp-stages-wrap');
    const sl = $('pp-stages');
    const ssWrap = $('pp-ss-wrap');
    const ss = $('pp-ss');
    const ssEmpty = $('pp-ss-empty');
    const smWrap = $('pp-sm-wrap');
    const sm = $('pp-sm');
    const rows = $('pp-res-rows');
    if (!res || !resT || !resSubj || !ss || !sm || !rows) return false;
    const usable = stages.filter((s) => s && s.id != null && name(s));
    // the first stage that has a subject (else one with grades): kindergarten alone would open on an empty choice
    const first =
      usable.find((s) => studiesFor(Number(s.id), null).length > 0) ||
      usable.find((s) => (s.grades || []).length > 1) ||
      usable[0] ||
      null;
    let stage: Stage | null = first;
    let grade: Grade | null = null; // null = the whole stage
    let subj: Study | null = null;
    let delivery = '';
    let forced = false;
    let req = 0;
    const sid = () => (stage ? Number(stage.id) : null);
    const gid = () => (grade ? Number(grade.id) : null);
    const reveal = (scroll: boolean) => {
      res.hidden = false;
      res.classList.remove('pp-in');
      void res.offsetWidth;
      res.classList.add('pp-in');
      if (scroll) res.scrollIntoView({ behavior: reduce ? 'auto' : 'smooth', block: 'nearest' });
    };
    const show = async (scroll: boolean) => {
      const id = ++req;
      const where = grade || stage;
      // the card answers the tap at once (its title, scrolled into view), the courses follow
      resT.textContent = [subj ? name(subj) : '', where ? name(where) : ''].filter(Boolean).join(' · ');
      res.setAttribute('aria-busy', 'true');
      reveal(scroll);
      const m = await getJson<{ courses?: number; items?: Row[] }>('/match?' + matchQuery(subj, delivery, sid(), gid()));
      if (id !== req) return;
      res.removeAttribute('aria-busy');
      resSubj.textContent = '';
      const list = m && Array.isArray(m.items) ? m.items.filter((r) => r && r.id != null && r.title) : [];
      paintRows(rows, list.slice(0, SHOWN));
      const p: Record<string, string> = {};
      if (stage) p.stage_id = String(stage.id);
      if (grade) p.grade_id = String(grade.id);
      if (m && !list.length && dict.empty) resSubj.append(h('p', 'pp-res__empty', dict.empty));
      else if (!m && dict.pk) {
        // /match gave no answer (offline, rate limit, an error): say so with a retry; the link to every course is under it
        const line = h('p', 'pp-res__empty', dict.pk.failed);
        line.setAttribute('role', 'status');
        const again = h('button', 'pp-ghost m-jelly pp-res__again', dict.pk.again);
        again.type = 'button';
        again.addEventListener('click', () => show(false));
        // after a 429 no call goes out before Retry-After: the button counts down instead of doing nothing
        const tick = () => {
          if (id !== req) return;
          const s = Math.ceil(waitMs() / 1000);
          again.disabled = s > 0;
          again.textContent = s > 0 ? `${dict.pk!.again} (${fmt.format(s)})` : dict.pk!.again;
          if (s > 0) window.setTimeout(tick, 1000);
        };
        tick();
        resSubj.append(line, again);
      }
      resSubj.hidden = !resSubj.childElementCount;
      if (resAll) resAll.href = explore(p);
    };
    const refresh = () => {
      if (!res.hidden) show(false);
    };
    const paintModes = () => {
      const ms = modesOf(subj, sid(), gid());
      if (!subj || !smWrap) {
        if (smWrap) smWrap.hidden = true;
        delivery = '';
        forced = false;
        return;
      }
      // a mode the subject has no course in, or one the last subject forced (its only mode), is not a choice
      if ((delivery && !ms.includes(delivery)) || forced) delivery = '';
      forced = ms.length === 1;
      if (forced) delivery = ms[0];
      const items = (ms.length > 1 ? ['any', ...ms] : ms).map((m) => ({ id: m, label: dict.modes[m] || m }));
      radios(sm, items, delivery || 'any', (id) => {
        delivery = id === 'any' ? '' : id;
        refresh();
      });
      // one way to study is not a choice: the group shows only when there is something to pick
      smWrap.hidden = ms.length < 2;
    };
    const paintSubjects = () => {
      const list = studiesFor(sid(), gid());
      if (!subj || !list.some((s) => s.key === subj!.key)) subj = list[0] || null;
      if (ssWrap) ssWrap.hidden = !list.length;
      if (ssEmpty) ssEmpty.hidden = list.length > 0;
      radios(ss, list.map((s) => ({ id: s.key, label: name(s) })), subj ? subj.key : '', (k) => {
        subj = list.find((s) => s.key === k) || null;
        paintModes();
        refresh();
      });
      paintModes();
    };
    const pickStage = (s: Stage | null) => {
      stage = s;
      grade = null;
      const gr = (s?.grades || []).filter((g) => g && g.id != null && name(g));
      if (chips && chipsWrap && gr.length) {
        const items = [{ id: '', label: dict.wholeStage }].concat(gr.map((g) => ({ id: String(g.id), label: name(g) })));
        radios(chips, items, '', (id) => {
          grade = gr.find((g) => String(g.id) === id) || null;
          paintSubjects();
          refresh();
        });
        chipsWrap.hidden = false;
      } else if (chipsWrap) chipsWrap.hidden = true;
      paintSubjects();
      refresh();
    };
    if (sw && sl && usable.length) {
      radios(sl, usable.map((s) => ({ id: String(s.id), label: name(s) })), first ? String(first.id) : '', (id) =>
        pickStage(usable.find((s) => String(s.id) === id) || null),
      );
      sw.hidden = false;
    }
    pickStage(first);
    go?.addEventListener('click', (e) => {
      if (go.dataset.fixed) return; // the landing editor chose where it leads
      e.preventDefault();
      show(true);
    });
    return true;
  };

  // an older server has no study_subjects: its subject categories stand in (keyed cat:<id>, the old /match subject)
  const studyList = (o: Opts | null): Study[] => {
    if (o && Array.isArray(o.study_subjects))
      return o.study_subjects.filter((s) => s && typeof s.key === 'string' && s.key && name(s));
    return (o && Array.isArray(o.subjects) ? o.subjects : [])
      .filter((s) => s && s.id != null && name(s))
      .map((s) => ({ ...s, key: `cat:${s.id}` }));
  };

  const setOptions = (o: Opts | null) => {
    subjects = (o && Array.isArray(o.subjects) ? o.subjects : []).filter((s) => s && s.id != null && name(s));
    studies = studyList(o);
    paintMarquee();
    if (who === 'teacher') {
      const top = subjects.filter((s) => s.key).slice(0, 8);
      if (!top.length) return;
      // the picker is offered only when the endpoint answers for the first subject; else the card stays a join card
      demand(String(top[0].id)).then((ok) => {
        if (!ok || !form) return;
        // the picker is here: «كيف تنضم» may say the demand is shown on this page
        root.querySelectorAll<HTMLElement>('[data-live]').forEach((p) => (p.textContent = p.dataset.live || p.textContent));
        paintChips(top, () => {
          if (dStats) dStats.hidden = true;
          if (dNote) dNote.hidden = true;
        });
        form.hidden = false;
        go?.addEventListener('click', (e) => {
          e.preventDefault();
          if (picked) demand(picked).then(() => card?.scrollIntoView({ behavior: reduce ? 'auto' : 'smooth', block: 'nearest' }));
        });
      });
      return;
    }
    const stages = (o && Array.isArray(o.stages) ? o.stages : []).filter((x) => x && x.id != null && name(x) && !x.contact_only);
    stageFlow(stages);
  };

  // a subject's line glyph, by its key and its names; a book for one we have no picture for
  const GLYPHS: [RegExp, string][] = [
    [/math|رياضيات|statist|إحصاء/i, '<rect x="5" y="3" width="14" height="18" rx="2.5"/><path d="M8.5 7.5h7M9 12h.01M12 12h.01M15 12h.01M9 16h.01M12 16h.01M15 16h.01"/>'],
    [/phys|فيزياء/i, '<ellipse cx="12" cy="12" rx="9" ry="3.6"/><ellipse cx="12" cy="12" rx="9" ry="3.6" transform="rotate(60 12 12)"/><ellipse cx="12" cy="12" rx="9" ry="3.6" transform="rotate(120 12 12)"/>'],
    [/chem|scien|كيمياء|علوم/i, '<path d="M10 3h4M10.5 3v6L5.6 17.6A2.2 2.2 0 0 0 7.5 21h9a2.2 2.2 0 0 0 1.9-3.4L13.5 9V3M8 15h8"/>'],
    [/bio|أحياء/i, '<path d="M5 19c0-9 5-14 15-14 0 10-5 15-14 14M5 21c1-5 4-8 8-10"/>'],
    [/quran|islam|relig|قرآن|دين|إسلام/i, '<path d="M4 19V9l8-5 8 5v10M4 19h16M9.5 19v-4.5a2.5 2.5 0 0 1 5 0V19"/>'],
    [/english|french|german|lang|انجليزي|إنجليزي|فرنس|ألمان/i, '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18"/>'],
    [/arab|عربي|نحو/i, '<path d="M4 20l1.2-4.4L16 4.8a2 2 0 0 1 2.8 0l.4.4a2 2 0 0 1 0 2.8L8.4 18.8zM14 7l3 3"/>'],
    [/program|comput|code|برمج|حاسب|تقنية/i, '<path d="M8 8l-4 4 4 4M16 8l4 4-4 4M13.5 5l-3 14"/>'],
    [/hist|geo|social|تاريخ|جغراف|دراسات|اجتماع/i, '<path d="M9 4L3 6.5v13L9 17l6 2.5 6-2.5V4l-6 2.5zM9 4v13M15 6.5v13"/>'],
  ];
  const subjGlyph = (s: Subj): string => {
    const all = Object.values(s as unknown as Record<string, unknown>).filter((v) => typeof v === 'string').join(' ');
    return (GLYPHS.find(([re]) => re.test(all)) || [null, '<path d="M4 5.5A2.5 2.5 0 0 1 6.5 3H20v15H6.5A2.5 2.5 0 0 0 4 20.5zM4 20.5A2.5 2.5 0 0 0 6.5 21H20v-3"/>'])[1] as string;
  };

  // the subjects marquee (parent, teacher): real subject names, two rows, duplicated for a seamless loop. Too few to fill
  // the width once (a loop would show the same pill twice) = one still row; a handful = one moving row
  const paintMarquee = () => {
    const sec = $('pp-subjects');
    const m = $('pp-marq');
    // the real school subjects when there are enough of them, else the subject categories
    const real = studies.length >= 3 && !studies[0].key.startsWith('cat:');
    const src: Subj[] = real ? studies : subjects;
    if (!sec || !m || src.length < 3) return;
    m.textContent = '';
    const list = src.slice(0, 14);
    (list.length < 6 ? [0] : [0, 1]).forEach((row) => {
      const rowEl = h('div', `pp-mrow${row ? ' is-rev' : ''}`);
      const items = row ? list.slice().reverse() : list;
      [0, 1].forEach((copy) => {
        items.forEach((s, i) => {
          const a = h('a', `pp-mpill pp-sc${(i + row * 3) % 7}`);
          a.href = real ? explore({}) : explore({ subject: String(s.id) });
          const ic = h('span', 'pp-mpill__i');
          ic.setAttribute('aria-hidden', 'true');
          ic.innerHTML = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${subjGlyph(s)}</svg>`;
          a.append(ic, h('span', '', name(s)));
          if (copy || row) {
            a.tabIndex = -1;
            a.setAttribute('aria-hidden', 'true');
          }
          if (copy) a.dataset.copy = '';
          rowEl.append(a);
        });
      });
      m.append(rowEl);
    });
    sec.hidden = false;
    const fit = () => {
      const own = Array.from(m.querySelectorAll<HTMLElement>('.pp-mrow:first-child > :not([data-copy])'));
      const once = own.reduce((w, a) => w + a.offsetWidth + 12, 0); // 12 = the row's gap
      m.classList.toggle('is-still', once < m.clientWidth);
    };
    fit();
    if (typeof ResizeObserver === 'function') new ResizeObserver(fit).observe(m);
  };

  // the live /options first (a new or removed course shows at once); the copy baked in at build time only when the
  // API does not answer
  const baked = $('pp-options');
  let bakedOpts: Opts | null = null;
  try {
    bakedOpts = baked?.textContent ? JSON.parse(baked.textContent) : null;
  } catch {
    bakedOpts = null;
  }
  getJson<Opts>('/options').then((o) => {
    const use = o && Array.isArray(o.subjects) ? o : bakedOpts;
    if (use) setOptions(use);
  });

  // ---- /highlights: the course wave in the hero and the live reviews
  const wave = $('pp-wave');
  const track = $('pp-wave-track');
  const courseCard = (c: Course, j: number, hidden: boolean) => {
    const title = (lang === 'en' && c.title_en) || c.title;
    const item = h('div', 'pp-wv');
    if (hidden) item.setAttribute('aria-hidden', 'true');
    const a = h('a', 'pp-wv__card');
    a.href = courseHref(c.id);
    a.style.setProperty('--j', String(j));
    if (hidden) a.tabIndex = -1;
    const inner = h('span', 'pp-wv__in');
    const cov = h('span', `pp-wv__cov pp-cv${c.id % covers}`);
    if (c.image && /^https:\/\//.test(c.image)) {
      const img = new Image(200, 94);
      img.alt = '';
      img.loading = 'lazy';
      img.decoding = 'async';
      img.src = c.image;
      img.addEventListener('error', () => img.remove());
      cov.append(img);
    }
    const mode = h('span', 'pp-wv__cat', c.mode === 'center' ? dict.show.center : dict.show.online);
    cov.append(mode);
    if (c.badge) cov.append(h('span', 'pp-wv__badge', c.badge));
    const body = h('span', 'pp-wv__b');
    const tt = h('span', 'pp-wv__t', title);
    tt.dir = 'auto';
    body.append(tt);
    const foot = h('span', 'pp-wv__f');
    if (typeof c.rating === 'number' && c.rating > 0) {
      const r = h('span', 'pp-wv__r');
      r.setAttribute('aria-label', dict.show.rating.replace('{n}', fmt.format(c.rating)));
      r.append(h('i', '', '★'), document.createTextNode(' ' + fmt.format(c.rating)));
      foot.append(r);
    }
    if (c.students > 0) foot.append(h('span', '', plain(dict.show.students, c.students)));
    body.append(foot);
    const pr = money(c.price, c.currency);
    if (pr) body.append(h('b', 'pp-wv__p', pr));
    if (c.teacher) {
      const m = h('span', 'pp-wv__m', c.teacher);
      m.dir = 'auto';
      body.append(m);
    }
    inner.append(cov, body);
    a.append(inner);
    item.append(a);
    return item;
  };
  const paintWave = (courses: Course[]) => {
    if (!wave || !track) return;
    const list = courses.filter((c) => c && c.id != null && c.title).slice(0, 12);
    if (!list.length) return;
    // at least 12 cards per half so the loop never shows a gap at 1360 px
    const half: Course[] = [];
    while (half.length < 12) half.push(...list);
    half.length = Math.max(12, list.length);
    track.textContent = '';
    [0, 1].forEach((copy) => half.forEach((c, i) => track.append(courseCard(c, copy * half.length + i, copy > 0 || i >= list.length))));
    wave.hidden = false;
  };

  const qSec = $('pp-quotes');
  const qList = $('pp-qlist');
  const paintQuotes = (rows: Review[]) => {
    if (!qSec || !qList) return;
    rows
      .filter((r) => r && r.name && r.text)
      .slice(0, Math.max(0, 6 - qList.children.length))
      .forEach((r) => {
        const li = h('li', `pp-qcard pp-q${qList.children.length % 3}`);
        const mark = h('span', 'pp-qmark', '“');
        mark.setAttribute('aria-hidden', 'true');
        const n = Math.max(1, Math.min(5, Math.round(r.stars || 5)));
        const st = h('span', 'pp-qstars', '★★★★★'.slice(0, n));
        st.setAttribute('role', 'img');
        st.setAttribute('aria-label', dict.stars.replace('{n}', String(n)));
        const bq = h('blockquote');
        bq.dir = r.lang === 'ar' ? 'rtl' : 'ltr';
        bq.append(h('p', '', r.text));
        const sub = r.kind === 'teacher' ? r.teacher : r.course;
        const whoEl = h('span', 'pp-qwho', sub ? `${r.name} · ${sub}` : r.name);
        whoEl.dir = 'auto';
        li.append(mark, st, bq, whoEl);
        qList.append(li);
      });
    if (qList.children.length) qSec.hidden = false;
  };

  // verified teachers who opted in to a public card: renders only when the endpoint answers with some
  const tc = $('pp-tcards');
  if (tc && dict.years)
    getJson<{ teachers?: Tch[] } | Tch[]>('/teachers').then((d) => {
      const list = (Array.isArray(d) ? d : d && Array.isArray(d.teachers) ? d.teachers : []).filter((x) => x && (x.first_name || x.name)).slice(0, 4);
      if (!list.length) return;
      list.forEach((x, i) => {
        const nm = x.first_name || x.name || '';
        const li = h('li', `pp-tcard pp-tc${i % 4}`);
        const av = h('span', 'pp-tcard__av');
        if (x.avatar_url && /^https:\/\//.test(x.avatar_url)) {
          const img = new Image(124, 124);
          img.alt = '';
          img.loading = 'lazy';
          img.src = x.avatar_url;
          img.addEventListener('error', () => img.remove());
          av.append(img);
        } else av.textContent = nm.slice(0, 1);
        li.append(av, h('b', '', nm));
        const sj = (lang === 'en' && x.subject_en) || x.subject_ar || x.subject_en;
        if (sj) li.append(h('span', 'pp-tcard__s', sj));
        if (typeof x.years === 'number' && x.years > 0) li.append(h('span', 'pp-tcard__y', dict.years!.replace('{n}', fmt.format(x.years))));
        tc.append(li);
      });
      tc.hidden = false;
      const sec = $('pp-teachers');
      if (sec) sec.hidden = false; // the main page has the section only with someone to show
    });

  getJson<{ courses?: Course[]; testimonials?: Review[] }>('/highlights').then((d) => {
    if (!d || typeof d !== 'object') return;
    paintWave(Array.isArray(d.courses) ? d.courses : []);
    paintQuotes(Array.isArray(d.testimonials) ? d.testimonials : []);
  });
}

// ---- remember the language choice
document.querySelectorAll<HTMLAnchorElement>('[data-setlang]').forEach((a) =>
  a.addEventListener('click', () => {
    try {
      localStorage.setItem('nb_lang', a.dataset.setlang || '');
    } catch {
      /* private mode */
    }
  }),
);

// ---- the helper's face: both pupils follow the pointer (one passive listener, rAF-throttled), a glance when idle, a wink on touch
(() => {
  const bots = Array.from(document.querySelectorAll<HTMLElement>('.pp-bot'));
  if (!bots.length) return;
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (still) return;
  const aim = (b: HTMLElement, x: number, y: number) => {
    const r = b.getBoundingClientRect();
    if (!r.width) return;
    const dx = x - (r.left + r.width / 2);
    const dy = y - (r.top + r.height / 2);
    const d = Math.hypot(dx, dy) || 1;
    const k = Math.min(1, d / 120) * 1.6; // pupil travel, in the svg's 40-unit space
    b.style.setProperty('--gx', ((dx / d) * k).toFixed(2));
    b.style.setProperty('--gy', ((dy / d) * k).toFixed(2));
  };
  let raf = 0;
  let idle = 0;
  let px = 0;
  let py = 0;
  const glance = () => {
    window.clearTimeout(idle);
    idle = window.setTimeout(function again() {
      bots.forEach((b) => {
        b.style.setProperty('--gx', ((Math.random() * 2 - 1) * 1.4).toFixed(2));
        b.style.setProperty('--gy', ((Math.random() * 2 - 1) * 1).toFixed(2));
      });
      idle = window.setTimeout(again, 1800 + Math.random() * 2200);
    }, 4000);
  };
  const move = (e: PointerEvent) => {
    px = e.clientX;
    py = e.clientY;
    glance();
    if (raf) return;
    raf = requestAnimationFrame(() => {
      raf = 0;
      bots.forEach((b) => aim(b, px, py));
    });
  };
  const wink = (e: Event) => {
    const b = (e.target as HTMLElement).closest?.('.pp-bot') as HTMLElement | null;
    if (!b || b.classList.contains('wink')) return;
    b.classList.add('wink');
    window.setTimeout(() => b.classList.remove('wink'), 650);
  };
  document.addEventListener('pointermove', move, { passive: true });
  document.addEventListener('pointerdown', (e) => { move(e); wink(e); }, { passive: true });
  document.addEventListener('pointerover', wink, { passive: true });
  glance();
})();
