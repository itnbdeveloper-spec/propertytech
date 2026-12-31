# Dashboard + Shell — Component Design & Click-Flow Contract

> Decisions for New_UI parity. **No hardcoded HTML demo numbers.**  
> Live data only via BLoC / Dio / TeamMessagesService / KPI APIs.

## Design system (every component)

| Token | Value |
|---|---|
| Font | Inter (app typography) 400/500/600/700 |
| Brand green | `#047857` / accent `#10B981` / soft `#ECFDF5` |
| Line | `#E5E7EB` · Soft `#F3F4F6` · Ink `#111827` |
| Radius | cards 12–14 · controls 7–10 · pills 999 |
| Topbar | h64 · pad 0 24 · gap 10–16 |
| Sidebar | w240 · pad 20×16 · nav h44 · gap 4 |
| Motion | fadeUp stagger 90ms · hover −2px 150ms · count-up ~550–1400ms · reduce-motion respected |

## Shell click flows (decided)

| Control | Behavior | Destination |
|---|---|---|
| Brand / Dashboard | Navigate | `/dashboard` |
| Nav items | Navigate + RBAC | Existing routes (`/properties`, `/requirements`, `/users`, …) |
| Side user | Navigate | `/profile` |
| AI Search | Overlay + live search | Existing `AiSearchService` results → entity routes |
| **Create → New lead** | Navigate | `/requirements?action=add` |
| **Create → Add property** | Navigate | `/properties?action=add` |
| **Create → Schedule follow-up / site visit** | Navigate | `/requirements?tab=Follow-ups` (create from that surface) |
| **Notifications** | Open existing panel (keep functional drawer until dropdown port) | Mark read / deep-link; “View all” stays panel for now |
| **Messages icon** | Preview popover (recent threads) → **Open inbox** | `/messages` (New_UI chrome, live TeamMessagesService) |
| Account → Profile | Navigate | `/profile` |
| Account → Settings | Navigate | `/settings` |
| Account → Support | Navigate | `/support` |
| Account → Dark | Toggle | `ThemeManager.toggleTheme()` |
| Account → Logout | Auth | `LogoutRequested` |

## Dashboard click flows (decided)

| Control | Destination |
|---|---|
| Period / Business / Lead Type | `UpdateKpiFilter` → reload KPIs |
| Applied chip × | Reset filters to Monthly / Both / Both |
| Inventory / Total Leads / Telecallers stats | Existing `KpiDrilldownDialogs` |
| Journey CTAs | Drilldowns or `/requirements?tab=Follow-ups` / `/users` as already wired |
| Locality / map / demand | Existing inventory & leads drilldowns |
| Recent property | Property drawer / detail |
| Schedule Call / WA | `url_launcher` |
| Follow-ups View all | `/requirements?tab=Follow-ups` |
| Recent Status Changes (when present) | Row → lead; View all → `/requirements` |

## Destination page New_UI ownership

| Page | Status | Rule |
|---|---|---|
| `/users`, `/library`, `/support`, `/bin` | Done | Keep |
| `/messages` | **In progress** | Restyle header + list + bubbles to messages.html chrome; **keep** TeamMessagesService |
| `/requirements`, `/properties` | Later phase | Do not fake dead buttons; when Create opens them, host page may still be legacy until dedicated New_UI pass |
| Notifications full page | Deferred | Panel remains source of truth until `/notifications` New_UI |

## Anti-patterns

- Do not copy HTML mock conversation / KPI numbers into Flutter.
- Do not leave Create / Messages / Account items that navigate nowhere.
- Do not invent Notes persistence without API.
