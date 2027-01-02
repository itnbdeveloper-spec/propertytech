# PropKart Dashboard — Complete New_UI Extraction

> **Source of truth (HTML):** `C:/NB/UI by shubhangi/Propkart/index.html`  
> **Linked assets:** `assets/shell.css`, `shell.js`, `pages.css`, `fixes.css`, `fixes.js`, `dropdown.css`, `dropdown.js`, `dark-fix.css`, `sb-resize.js`, `dash-pop.js` (journey helpers; may be inlined/fallback in index)  
> **Font:** Inter 400 / 500 / 600 / 700 / 800  
> **Scope:** Every shell + dashboard component, token, motion, interaction. Nothing invented beyond the prototype.

**Legend**
- `[SHELL]` — global chrome (sidebar / topbar / AI search / menus) shared across pages  
- `[PAGE]` — dashboard body only  
- **Working buttons rule:** every control below must map to a real Flutter route, BLoC/API, or launcher — no decorative dead UI.

---

## 0. Page composition (top → bottom)

```
[SHELL] App (.app)
├── [SHELL] Sidebar (.sidebar / .side-inner)
│   ├── Brand
│   ├── Nav (+ Campaign subnav)
│   └── Side user card
└── [SHELL] Main (.main)
    ├── [SHELL] Topbar (.topbar)
    │   ├── Sidebar toggle
    │   ├── AI Search (.ais)
    │   └── Actions: Create · Notifications · Messages · Account
    └── [PAGE] Content
        ├── Greeting (.greet)
        ├── Filters (.filters)
        ├── Top stats (.stats)
        ├── Journey header + Journey cards (.journey)
        ├── Locality Intelligence (title + data-quality + source chips)
        ├── Map + Inventory (.loc-grid)
        ├── Lead Area Demand (.demand)
        ├── Bottom grid (.bottom)
        │   ├── Recent Properties (.rp)
        │   ├── Notes (.note)
        │   └── Scheduled (.sched)
        └── Recent Status Changes (.rs-card)
```

**Present in CSS but NOT in live markup (do not fake unless product asks):** Lead Lifecycle Pipeline (`.pipe`), page footer.

---

## 1. Design tokens

### 1.1 Color — light (`:root`)

| Token | Hex | Use |
|---|---|---|
| `--ink` | `#111827` | Primary text |
| `--ink2` | `#374151` | Secondary text / nav idle |
| `--muted` | `#6B7280` | Captions |
| `--muted2` | `#9CA3AF` | Tertiary |
| `--line` | `#E5E7EB` | Borders |
| `--soft` | `#F3F4F6` | Hover wash |
| `--bg` | `#F9FAFB` | Soft surfaces |
| `--green` | `#047857` | Brand / active |
| `--green2` | `#10B981` | Accent / active bullet |
| `--green-bg` | `#ECFDF5` | Active nav / soft brand |
| `--green-line` | `#A7F3D0` | Selected rings |
| `--blue` | `#1D4ED8` | Journey Leads |
| `--blue2` | `#2563EB` | Meta / links |
| `--blue-bg` | `#EFF6FF` | Soft blue |
| `--amber` | `#D97706` | Follow-ups / warn |
| `--amber-bg` | `#FFFBEB` | Soft amber |
| `--amber-line` | `#FDE68A` | Amber border |
| `--violet` | `#7C3AED` | Sales journey / Housing |
| `--violet-bg` | `#F5F3FF` | Soft violet |
| `--violet-line` | `#DDD6FE` | Violet border |
| `--red` | `#EF4444` | Danger / badge |
| `--red-bg` | `#FEF2F2` | Soft red |
| `--pink` | `#EC4899` | Accent (rare) |
| `--cyan` | `#06B6D4` | Webhook / telecaller KPI |
| `--radius` | `12px` | Default card radius |
| `--sbw` | runtime | Sidebar width (default 240) |

### 1.2 Color — dark (`html.pk-dark`)

Persisted `localStorage.pk.dark === "1"`. Surfaces: page `#10172B`, sidebar `#0D1426`, topbar `#131B32`, cards `#17203A`.

| Token | Dark |
|---|---|
| `--ink` | `#E6EAF3` |
| `--ink2` | `#C4CCDB` |
| `--muted` | `#949EB4` |
| `--line` | `#2A3655` |
| `--soft` | `#1E2947` |
| `--bg` | `#10172B` |
| `--green` | `#34D399` |
| `--green-bg` | `#123A35` |
| `--blue` | `#7AA7FF` |
| `--amber` | `#FBBF24` |
| `--violet` | `#B79CFF` |

Convention: `--dkb-*` backgrounds · `--dkr-*` borders · `--dkt-*` text accents.

### 1.3 Typography

| Role | Size / weight | Notes |
|---|---|---|
| Base body | 14 / 400 | Inter, antialiased |
| Brand name | 18 / 600 | Sidebar |
| Greeting `h1` | 24 / 700 | “Propkart Admin” |
| Greeting small | 13 / 500 | “Good Evening, 👋” |
| Greeting `p` | 13 / muted | Subcopy |
| Section h2/h4 | 15 / 600–700 | Locality / cards |
| Filter label | 8 / 600 UPPER | “FILTER DASHBOARD” |
| Stat label `.k` | 9 / 600 | + 5px color dot |
| Stat value `.v` | 26 / 700 | Count-up target |
| Journey number | 30 / 700 | letter-spacing ~3 |
| Journey body | 12 / 600 | |
| Journey CTA | 10.5 / 600 · h 27 | |
| Nav item | 14 / 500 (600 active) | h 44 |
| Side user name | 13 / 600 | |
| Side user role | 11 / muted | |
| Price (props) | 15 / 700 green | |

### 1.4 Spacing / radii / elevation

- Content pad: `10–24px` horizontal, section gap `16px`
- Topbar height: **64px** sticky `z-index` high
- Sidebar: pad `20×16`, nav gap `4`, item radius `10`, brand margin-bottom `28`
- Cards: radius `12–14`, border `1px var(--line)`
- Pills / chips: radius `999`
- Inputs / buttons: radius `8–10`
- Dialogs: radius `16–20`
- Dropdown shadow: `0 18px 44px -12px rgba(15,23,42,.28)` (approx)

### 1.5 Icon system

- Stroke icons `.ico` 18×18, stroke 1.8, round caps/joins
- Small `.ico-sm` 14×14
- Recurring: dashboard grid, house, ID/leads, people, bars, target, link, DB, route, books, settings, support, trash, chevrons, search, bell, message, plus, moon, user, logout, keyboard, calendar, phone, WhatsApp, pin, filter, download, mail, eye, list
- Emoji/glyphs: 👋 greet · ✦ AI · › journey connectors · 📞 · 📌 · 💬

---

## 2. App shell `[SHELL]`

### 2.1 Sidebar

| Element | Spec | Interaction |
|---|---|---|
| Width | `var(--sbw)` default **240**, drag **200–380**, dbl-click reset 240 | Persist `pk.sbw`; ←/→ ±16 when focused |
| Grip | Right edge; hover shows green 2px | `sb-resize.js` |
| Brand | 36×36 r9 dark tile + mark · “PropKart - CRM” 18/600 | → Dashboard |
| Nav item | h44 · pad 0 16 · gap 12 · r10 · ink2 | Hover soft; **active** green-bg + green text + green2 7px bullet |
| Campaign group | Caret; expands subnav | Connections, Sources |
| Subnav | margin-left 24 · left border · pad-left 12 | Same height items |
| Side user | Border card · avatar 32 · name/role · chevron | → Profile; hover green border/bg |

**Nav destinations (prototype → Flutter routes)**

| Label | HTML | Flutter |
|---|---|---|
| Dashboard | `index.html` | `/dashboard` |
| Properties | `properties.html` | `/properties` |
| Leads | `leads.html` | `/requirements` (or leads alias) |
| Campaign Leads | `campaign-leads.html` | `/campaign/leads` |
| Employees | `employees.html` | `/users` |
| Reports | `reports.html` | `/reports/...` |
| Connections | `connections.html` | integration/connections route |
| Sources | `sources.html` | sources route |
| Lead Allocation | `lead-allocation.html` | `/admin/lead-allocation` |
| Library | `library.html` | `/library` |
| Settings | `settings.html` | `/settings` |
| Support | `support.html` | `/support` |
| Recycle Bin | `recycle-bin.html` | `/bin` |

**Responsive:** ≤900 sidebar becomes overlay (`sb-open` + scrim); desktop can hide (`sb-hidden`, persist `pk.sb`).

### 2.2 Topbar

| Element | Spec | Interaction |
|---|---|---|
| Bar | h64 · sticky · border-bottom · pad 0 24 · gap 16 · z high | |
| Toggle | Hamburger | Show/hide sidebar |
| AI Search | See §3 | Ctrl/⌘K, `/` |
| Create | Primary-ish button + menu | New lead · Add property · Schedule follow-up · (Add note) |
| Notifications | Icon + red badge count | Tabs All/Leads/System · mark all read · View all |
| Messages | Icon + green badge | Preview threads · Open inbox |
| Account | Avatar/menu | Theme row · Dark toggle · Profile · Settings · Shortcuts · Support · Logout |

### 2.3 AI Search `[SHELL]`

| State | UI |
|---|---|
| Idle | Chip “AI Search” · typewriter hint · ⌘K / Ctrl K · Go |
| Focus | Animated gradient border (`aisFlow`) |
| Open popover | Suggestions · Recent · Popular · “Try asking” · kbd foot |
| Typing | Ask AI row + matches + View all |
| Ask | Shimmer then answer from dashboard numbers |
| Keys | ↑↓ Enter Esc · clear · dim click closes |
| ≤900 | Hide chip label + kbd chrome |

### 2.4 Global overlays `[SHELL]`

- Create / Notif / Msg / User dropdowns (`.hdd-pop`)
- Shortcuts dialog (`.pk-keys`) — `?` or menu
- Export menu + toast (any Export)
- Mobile sidebar scrim
- Dark mode toggle (persist)

---

## 3. Dashboard page `[PAGE]`

### 3.1 Greeting `.greet`

- Small: time-of-day + 👋  
- H1: admin/user display name  
- P: “Here's what's happening with your business today.”

### 3.2 Filters `.filters#dashFilters`

| Control | Options | Behavior |
|---|---|---|
| Period | Monthly / Weekly / Yearly / Custom | Dual dates + calendar; Clear/Cancel/Apply |
| Business | Rent / Re-sale / Both | Sets listing mode filter |
| Lead Type | Both / Listing / Requirement | Lead slice |
| Applied chips | Summary popover | Per-filter reset · Remove all |

Default prototype: Period Oct 2026 · Business Rent · Type Both. Esc/outside closes pops.

### 3.3 Top stats `.stats`

| KPI | Dot color | Prototype value | Click |
|---|---|---|---|
| Available Inventory | `#10B981` | 177 | Inventory drill (`PK.open('avail')`) |
| Total Leads | `#6366F1` | 1243 | Total leads drill |
| Telecallers `[data-tc]` | `#06B6D4` | 2 | `employees.html#telecallers` |

- Card ~120×68 · label 9/600 + 5px dot · value 26/700  
- Enter animation: `fadeUp` stagger `--i * 90ms`  
- Values: `[data-count]` **count-up** ~1400ms ease-out cubic  
- Telecallers card hidden unless routing target = Telecaller

### 3.4 Journey section `.journey`

Header meta: “Activity: {period}” (11/600). Optional routing chip when telecaller mode.

| # | Tag | Theme | Body cues | CTA | Destination |
|---|---|---|---|---|---|
| 01 | Leads | Blue | Count · “All-time leads” | View details | Journey leads pop / drill |
| 02 | Telecallers | Green | Allocated / telecaller pills | View details | Employees `#telecallers` |
| 03 | Sales | Violet | “View sales journey” | View details | Sales journey pop |
| 04 | Follow-ups | Amber | Today / Due counts | View follow-ups | Leads `#followups` |
| 05 | Deals | Green | Won / Rejected | View deal details | Deals pop |

- Connectors: `›` between cards (not `+`)  
- Hover: `translateY(-2px)` + soft shadow · 150ms  
- Stagger `fadeUp`  
- `[data-tc]` cards visibility follows allocation routing

### 3.5 Locality Intelligence

1. **Title** — left green bar · “Locality Intelligence” · tag “Supply vs Demand”  
2. **Data quality bar** — total / mapped % · errored count “Click to inspect”  
3. **Source chips** — Meta `#2563EB` · Housing `#7C3AED` · Webhook `#0891B2` · Manual `#D97706` → source drill  
4. **Inventory chips** — Available / Rented Out / Sold Out / Total

### 3.6 Map + Inventory `.loc-grid`

**Map card**
- Tabs: Inventory (default) · All Leads · Listing Leads · Requirement Leads · Deals Won · Compare  
- Leaflet map · pins with count · drop+ripple · popup  
- Pin click → property/lead context

**Inventory card**
- “Available Inventory by Area” · View All  
- Big number (e.g. 124) · stacked bar · area list rows → `properties.html?area=…`

### 3.7 Lead Area Demand `.demand`

- Segment: Listing | Requirement  
- Grid of area % rows with green progress bars  
- View All (N)  
- Row click → properties or leads by mode

### 3.8 Bottom grid `.bottom` (≈564px | 1fr; stacks ≤1300)

**Recent Properties**
- Title + count badge · Filter · View All → Properties  
- Rows: RENT thumb · title · pin loc · green price · specs · Available badge  
- Hover: image scale 1.06  
- Click → property detail

**Notes**
- Add note · checklist done/delete/edit · pin/remind · pager · empty state  
- Local/`pk.notes` in prototype → Flutter must use real notes API if present, else scoped local-with-sync plan

**Scheduled**
- “N Pending” · segments Follow-ups | Site Visit Scheduled  
- Tabs Today / Due / Future  
- Row cards → detail overlay (Call / WhatsApp / Open in Follow-ups)  
- View All → leads follow-ups

### 3.9 Recent Status Changes `.rs-card`

- Title + subtitle · “View all” → Leads  
- Rows: avatar · who · pill from→to · relative time  
- Example transitions: Contacted→Interested, Assigned→Follow-up, Follow-up→Site visit done, Contacted→Not interested

---

## 4. Motion catalog

| Motion | Where | Spec |
|---|---|---|
| `fadeUp` | Stats, journey, stages | Staggered enter |
| Count-up | `[data-count]` | ~1400ms cubic out |
| `aisFlow` | AI search border | Looping gradient |
| `aisTwinkle` / caret / shim | AI idle/ask | Subtle |
| `pinDrop` / `pinRipple` | Map pins | On place |
| Card hover lift | Journey `[data-go]` | −2px + shadow 150ms |
| Thumb zoom | Recent props | scale 1.06 |
| Menu open | Dropdowns | opacity/transform 150–180ms |
| Sidebar width | Resize | 250ms ease |
| `prefers-reduced-motion` | Global | Disable animations; force opacity |

**Do not use:** purple glow, heavy multi-layer shadows, emoji noise beyond prototype, pulse connectors (prototype fixes turn them off).

---

## 5. Responsive breakpoints

| Max width | Behavior |
|---|---|
| 1300 | Loc grid / bottom / journey → fewer columns |
| 1000 | Popup grids collapse |
| 900 | Sidebar overlay · journey 2-col · Create label / AI chip label hide |
| 640 | Popups edge-to-edge |
| 560 | AI panel fullscreen (if enabled) |

---

## 6. Interaction → destination map (must stay working)

| Control | Prototype | Flutter must |
|---|---|---|
| Nav items | HTML pages | `go_router` existing routes + RBAC |
| Create → New lead | dialog / add-lead | Existing add-lead flow |
| Create → Add property | `add-property.html` | Existing add property |
| Create → Schedule follow-up | dialog | Existing follow-up create |
| Notifications | panel | Existing notification center / `/notifications` |
| Messages | inbox | Existing team messages |
| Account / Settings / Support / Logout | links | Existing routes + auth logout |
| Dark toggle | `pk.dark` | `ThemeManager` / existing dark mode |
| Filters | period/biz/type | Existing `KpiFilterParams` + `DashboardBloc` |
| Inventory / Total Leads KPI | pops | Existing `KpiDrilldownDialogs` (canonical KPIs) |
| Telecallers KPI / journey | employees#telecallers | `/users` + telecaller filter |
| Journey follow-ups / deals | leads / pops | Existing drilldowns / `/requirements` |
| Source chips | source pop | Existing source/integration drill if available |
| Map pins / inventory areas | properties?area | `/properties` + area query / drawer |
| Demand rows | properties/leads | Same |
| Recent property row | property.html | Property drawer / `/properties/:id` |
| Schedule row Call/WA | tel / wa.me | `url_launcher` |
| Status changes View all | leads | `/requirements` |
| AI Search | client mock answers | Existing AI search service (real backend) — UI chrome match |

---

## 7. Shell vs page ownership (for Flutter files)

| Shell-global (AppShell / sidebar / topbar) | Dashboard-page |
|---|---|
| Sidebar, brand, nav, user card, resize | Greeting |
| Topbar, Create, Notif, Msg, Account | Filters bar |
| AI Search overlay | Stats, Journey |
| Dark mode, shortcuts, export chrome | Locality, Map, Inventory, Demand |
| | Recent props, Notes, Scheduled, Status changes |

---

## 8. Explicit non-goals from HTML gaps

- Do **not** invent Lead Lifecycle Pipeline UI unless product confirms (CSS-only / commented in prototype).  
- Do **not** ship decorative Phoenix AI fab (prototype boot returns early “removed”).  
- Journey popups that are mock-only must wire to **real** PropKart drilldowns / routes, not fake HTML data.  
- KPI numbers must remain **canonical backend KPIs** (`kpi_rulebook` / `CanonicalKpiRepository`) — never compute authoritative counts in UI.
