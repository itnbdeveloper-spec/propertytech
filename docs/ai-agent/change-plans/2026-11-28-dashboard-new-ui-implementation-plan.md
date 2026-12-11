# Change Plan: Dashboard + App Shell New_UI (from `index.html`)

## 1. Task Metadata
- **Task Title**: Implement Dashboard New_UI + shell chrome parity from HTML prototype
- **Target Subsystem**: Flutter Presentation — `CRMAppShell` + `DashboardScreen` (+ related widgets)
- **Requester**: User — extract every component, design, then plan Flutter parity (packages, same experience)
- **UI Spec**: [`docs/ui/DASHBOARD_NEW_UI_EXTRACTION.md`](../../ui/DASHBOARD_NEW_UI_EXTRACTION.md)
- **Assigned Agent Role**: Frontend Architect / Flutter Engineer

---

## 2. Objective & Scope

### Primary objective
Deliver a **same-to-same visual and interaction experience** vs `index.html` for:
1. App shell (sidebar, topbar, AI search, create/notif/msg/account menus, dark mode, resize)
2. Dashboard body (greeting → filters → stats → journey → locality → map/inventory → demand → bottom grid → status changes)

Every visible button must call an **existing working path** (route, BLoC event, Dio API, or `url_launcher`). Prefer restyle + rewire over inventing new APIs.

### Non-goals
- Changing canonical KPI SQL / `CanonicalKpiRepository` formulas (unless product explicitly requests a documented KPI change)
- Inventing Lead Lifecycle Pipeline UI (absent from live HTML markup)
- Re-adding removed Phoenix AI fab
- Pushing to remote unless asked
- Role-specific dashboards (Sales / Telecaller / Super Admin) full redesign in the same first PR — **phase** after Admin dashboard parity (keep existing role routing intact)

### Authoritative sources
- **UI:** HTML extraction MD above  
- **KPI numbers:** PostgreSQL via existing dashboard/KPI APIs (`kpi_rulebook.dart`)  
- **Shell nav permissions:** `RoleGuard` / `PermissionMatrixService` / page controls  

---

## 3. Current Flutter ownership (as-is)

| Area | Path | Notes |
|---|---|---|
| Shell | `lib/core/design_system/widgets/app_shell.dart` | Large; already has AI search overlay, notifications, sidebar width |
| Sidebar | `lib/features/shell/widgets/sidebar.dart` | Nav registry driven |
| Dashboard | `lib/features/dashboard/screens/dashboard_screen.dart` | ~2.9k lines; WelcomeHeader, filters, KPIs, pipeline funnel, locality section, recent props, schedule, followups |
| Widgets | `lib/features/dashboard/widgets/*` | StatCard, InventoryDemandAnalyticsSection, PipelineFunnelBar, etc. |
| BLoC / repo | `dashboard_bloc.dart`, `dashboard_repository.dart` | Keep |
| Map | `flutter_map` already in `pubspec.yaml` | Prefer reuse over Leaflet JS |
| Motion | `app_motion.dart` | Extend with page-local tokens |

**Gap:** Visual language is still CRM tokens (terracotta/plum), not emerald Inter system from HTML. Layout density and journey/locality chrome differ. Shell AI search / menus need visual parity pass.

---

## 4. Files allowed to change (phased)

### Phase A — Tokens + shell chrome (no KPI math changes)
- `lib/features/dashboard/widgets/dashboard_ui/dashboard_tokens.dart` **(new)**
- `lib/features/dashboard/widgets/dashboard_ui/dashboard_widgets.dart` **(new)** — page presentational widgets
- `lib/features/shell/widgets/shell_ui/*` **(new)** OR restyle inside `sidebar.dart` + targeted `app_shell.dart` sections
- `lib/core/design_system/tokens/*` only if shared brand tokens need emerald alignment (prefer page/shell-local first)

### Phase B — Dashboard body rewrite (keep BLoC)
- `lib/features/dashboard/screens/dashboard_screen.dart` — compose New_UI; keep filter/KPI/drilldown methods
- `lib/features/dashboard/widgets/welcome_header.dart`, `stat_card.dart`, `inventory_demand_analytics_section.dart`, `recent_properties_card.dart`, `todays_schedule_card.dart`, `followups_card.dart`, `pipeline_funnel_bar.dart` — restyle or replace with `dashboard_ui` widgets
- Optional: `recent_status_changes` widget **(new)** if missing

### Phase C — Map / journey polish
- Map tabs + pins using `flutter_map`
- Journey cards wired to existing drills/routes
- Notes card: wire to real notes API if exists; else hide Add until API confirmed (no fake-only storage as “done”)

### Forbidden
- Manual edits to `*.g.dart`
- Destructive DB migrations
- Bypassing RBAC / inventing client-side authoritative KPI counts
- Dead buttons

---

## 5. Packages (use existing first)

| Need | Package | Status |
|---|---|---|
| Routing | `go_router` | Existing |
| State | `flutter_bloc` | Existing |
| HTTP | Dio via `ApiClient` / `DioClient` | Existing |
| Maps | `flutter_map` (+ latlong2 if present) | **Already in pubspec** — use for Inventory/Leads map |
| Charts / bars | Custom `CustomPainter` / simple Flutter widgets | Prefer **no new chart package** for stacked bars / progress (match HTML simplicity) |
| Count-up | Lightweight TweenAnimationBuilder / existing motion | Prefer **no new package** |
| URL launch | `url_launcher` | Existing |
| Dates | `intl` | Existing |
| Images | `cached_network_image` / `CrmNetworkImage` | Existing |
| Fonts | Inter via `google_fonts` **or** bundled Inter | Add `google_fonts` **only if** Inter not already shipped; otherwise use asset font already in project |

**Do not add** unless blocked: `flutter_leaflet` (redundant), heavy chart suites, animation engines (Rive/Lottie) for this page.

---

## 6. Same-to-same experience strategy

### 6.1 Visual parity checklist
1. Emerald token set (`DashTokens` / `ShellTokens`) matching extraction §1  
2. Inter typography scale matching extraction §1.3  
3. Sidebar active green wash + green2 bullet · 44px rows · resize grip  
4. Topbar 64px · AI search chip + focus gradient border · Create / badge menus  
5. Dashboard section order exactly as extraction §0  
6. Journey 5 cards with connectors `›`, hover lift 2px, stagger fadeUp  
7. Locality quality bar + source chips colors  
8. Map tabs + pin ripple (Flutter animation, not CSS keyframes)  
9. Bottom grid proportions · status pills from→to  
10. Dark mode surfaces using existing theme bridge mapped to HTML dark tokens  
11. `prefers-reduced-motion` / reduce motion → skip stagger & count-up  

### 6.2 Behavior parity (working buttons)
| HTML control | Flutter wire |
|---|---|
| Filters | Existing `_buildGlobalFilterBar` / `KpiFilterParams` / `DashboardBloc` |
| Available Inventory / Total Leads | `KpiDrilldownDialogs` / generic drilldown |
| Telecallers | `context.go('/users')` + role chip Telecaller (Employees New_UI) |
| Journey Follow-ups | Schedule/followups cards + `/requirements` or existing follow-up routes |
| Journey Deals Won/Rejected | Existing sales KPI drills / pipeline drills |
| Source chips | Existing integration/source drill if available; else navigate Sources page |
| Map / area rows | `/properties` + search/area + property drawer |
| Recent property | Existing property drawer / detail |
| Schedule Call/WA | `tel:` / WhatsApp URI |
| Create menu | Existing add-lead / add-property / create-followup entry points already in shell |
| Notifications / Messages | Existing shell panels & routes |
| AI Search | Existing `AiSearchPanel` / `AiSearchService` — **restyle chrome only**, keep real search |

### 6.3 KPI governance
- Display values **only** from `DashboardBloc` / KPI API responses  
- Before renaming/adding KPI cards, consult `lib/core/constants/kpi_rulebook.dart`  
- Telecallers KPI visibility follows allocation target role (already partially implemented)

### 6.4 Animation implementation (Flutter)
| HTML | Flutter |
|---|---|
| fadeUp stagger | `FadeTransition` + `SlideTransition` with `Interval` delays via one `AnimationController` on first paint |
| count-up | `TweenAnimationBuilder<double>` or `IntTween` |
| AI border flow | `ShaderMask` / rotating `SweepGradient` on focused search |
| Map pin drop | `AnimationController` scale+opacity per marker |
| Hover lift | `MouseRegion` + `AnimatedContainer` 150ms (web/desktop) |
| Reduced motion | `MediaQuery.disableAnimations` / `TickerMode` |

---

## 7. Implementation phases (execution order)

### Phase 0 — Spec lock (this doc) ✅
Extraction MD + this plan.

### Phase 1 — Shell New_UI chrome
1. Add `ShellTokens` + presentational pieces (nav item, brand, user card, top action icon button, badge, dropdown panel skin)  
2. Restyle `sidebar.dart` + critical topbar regions in `app_shell.dart` without breaking search/notifications logic  
3. Sidebar resize parity (if not already): clamp 200–380, persist width  
4. Verify: navigate every nav item, open Create/Notif/Msg/Account, AI search open/close, dark toggle  

### Phase 2 — Dashboard skeleton + filters + greeting + stats
1. `DashTokens` + `DashGreet`, `DashFilterBar`, `DashStatCard`  
2. Recompose top of `dashboard_screen.dart`  
3. Wire filters & KPI drills to existing methods  
4. Count-up + fadeUp  

### Phase 3 — Journey + locality + map/inventory/demand
1. `DashJourneyRow`, `DashLocalityHeader`, `DashSourceChips`, `DashMapCard`, `DashInventoryCard`, `DashDemandCard`  
2. Replace/restyle `InventoryDemandAnalyticsSection` + map  
3. Keep pipeline funnel **if** it remains product-required in Flutter even when HTML omits it — **decision gate:** confirm with product; default = keep Flutter funnel below journey / above locality (current position) labeled as PropKart authoritative, not HTML-extra invention of dead CSS  

### Phase 4 — Bottom grid + status changes
1. Restyle recent properties, schedule, followups  
2. Notes: only if backend/local feature exists; otherwise omit Add or deep-link Support/Notes feature  
3. Add Recent Status Changes if API exists; else derive from recent lead status events already fetched — **halt if underspecified**  

### Phase 5 — Verify
- `flutter analyze` touched paths  
- Targeted widget tests (dashboard load, filter tap, KPI open)  
- Manual web: Admin dashboard walkthrough matching extraction §0  
- Mobile ≤900: sidebar overlay, stacked grids  

---

## 8. Decision gates (halt & ask)

1. **Notes card persistence** — confirm real API vs omit  
2. **Recent Status Changes data source** — confirm endpoint / event stream  
3. **Pipeline funnel vs HTML omission** — keep Flutter authoritative funnel or hide for pixel-parity  
4. **AI Search answers** — keep server AI only (correct); do not port HTML mock `aiAnswer()` numbers  
5. Any new KPI name/color not in `kpi_rulebook`  

---

## 9. Verification plan

| Check | Command / action |
|---|---|
| Static | `flutter analyze lib/features/dashboard lib/features/shell lib/core/design_system/widgets/app_shell.dart --no-fatal-infos` |
| Safety | `flutter test test/core/ai_agent_safety_test.dart` |
| Targeted | Widget tests for dashboard sections + shell search open |
| Manual | Desktop + ≤900 width; every button in extraction §6 |
| KPI | Spot-check Inventory / Total Leads match API (not HTML demo numbers) |

---

## 10. Success criteria

- [ ] Visual match to `index.html` for shell + dashboard sections listed in extraction  
- [ ] No dead buttons  
- [ ] Canonical KPIs unchanged in meaning  
- [ ] Dark mode readable with emerald system  
- [ ] Analyze clean on touched files  
- [ ] Role dashboards still route correctly (Sales/Telecaller/SA)  

---

## 11. Stop

After Phase 0 docs are accepted, implement **Phase 1** only unless user says “implement all phases.” Do not push unless asked.
