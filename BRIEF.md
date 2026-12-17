# Brief: mapsmapsmaps

Small-area health maps of an ICB or sub-ICB, for NHS analysts who are new to R.

Revised 17 December 2026 from the original brief, after review with the owner.
Everything here is decided unless marked **Open**.

## Goal

Make a good choropleth map of one ICB or sub-ICB area, shaded by LSOA or MSOA,
in a couple of lines of R. Input is either a table already aggregated by area,
or raw records containing patient postcodes, which the package counts.

```r
patients |>
  count_postcodes(postcode, level = "msoa") |>
  icb_map(value = n, type = "count", within = "QT1")
```

`QT1` is the ODS code for NHS Nottingham and Nottinghamshire ICB.

## Project decisions

- Package name `mapsmapsmaps`. MIT licence for the code; bundled data keeps
  its own terms (OGL, with ONS and Ordnance Survey attribution) recorded in
  the package.
- Hosted on GitHub only for now. Not aiming at CRAN, so data size is not
  capped at 5 MB, but keep it reasonable.
- Users are new to R. Messages and errors use `cli`, say what went wrong in
  plain words, and say what to type to fix it. Keep arguments few and
  defaults sensible.
- Leaflet for interactive maps (`icb_map()`), ggplot2 for static maps
  (`icb_plot()`). No tmap.
- `level = "msoa"` is the default.
- Current ICB and sub-ICB boundaries only (April 2026). Store the lookup so
  that a later vintage (April 2027) is a data change, not a code change.

## Interface

### `count_postcodes(data, postcode, level = c("msoa", "lsoa"), id = NULL, flag = NULL, suppress_below = <option>, lookup = NULL)`

- Returns one row per area: code, friendly name, and `n`.
- Normalises case and spacing. Matches terminated postcodes as well as live ones.
- Counting:
  - With `id`: distinct patients per area. If one id appears in more than one
    area it is counted in each, and a message gives how many ids this affected
    (never the ids themselves). Labelled "patients".
  - Without `id`: one count per row, so a postcode appearing several times
    counts several times. Labelled "records".
- `flag`: a logical column such as did-not-attend. Returns numerator,
  denominator and proportion per area. With `id` the unit is the patient
  ("patients with any flag / patients"); without `id` it is the record. The
  output label says which.
- `lookup`: path to a local postcode file, for machines without internet
  access. Otherwise the lookup is downloaded once and cached.
- Reports how many rows were missing, invalid, unmatched, no fixed abode
  (`ZZ99` codes), and in Wales or Scotland. Welsh and Scottish postcodes are
  counted and reported but never drawn.
- Applies suppression (see below). Does not round: proportions are calculated
  from exact counts.

### `icb_map(data, value, type, within = NULL, site = NULL, distance = Inf, units = c("km", "mi"), area = NULL, level = NULL, denominator = NULL, per = NULL, scale = c("binned", "continuous"), breaks = "pretty", names = NULL, basemap = FALSE)`

- Returns a leaflet widget.
- `type` is required and never guessed, because 0.4 to 0.9 could be a
  proportion or a percentage below 1%.
  - `"count"`: whole numbers, comma labels. Suggest a denominator, since raw
    counts mostly map population.
  - `"proportion"`: must be 0 to 1; displayed as %.
  - `"percent"`: must be 0 to 100; warn if every value is 1 or less.
- `denominator` and `per` (such as 1000) calculate a rate.
- Which areas are drawn:
  - `within` (ODS or ONS code for an ICB or sub-ICB): every area in that
    ICB or sub-ICB, with empty areas shown as zero or suppressed. The number
    of patients outside it is reported.
  - `within = NULL`: every English area that has at least one patient, zoomed
    to fit the data.
  - `site` and `distance`: only areas whose population-weighted centre is
    within `distance` of the site, as a straight line. `site` is a postcode
    or a longitude/latitude pair. `units` is km (default) or miles.
  - `within` and `distance` combine: an area must meet both.
  - The number of patients left out (outside `within`, beyond `distance`,
    or outside England) is shown as a subtitle in `icb_plot()` and a text box
    in `icb_map()`, suppressed and rounded by the same rules as the map
    (for example "fewer than 7 patients beyond 30 km").
- `area` and `level` are inferred from `count_postcodes()` output, and can be
  given for other data.
- `names` supplies alternative area names.
- Scales: `scale = "binned"` (default) or `"continuous"`. Binned breaks are
  `"pretty"` (default), `"quantile"`, or a numeric vector. No `classInt`
  dependency. Sequential NHS blues.
- Hover label: friendly name, code, formatted value, and numerator/denominator
  where held.

### `icb_plot(...)`

Same data arguments as `icb_map()`, returns a ggplot, for Word, PowerPoint and
PDF. Two functions rather than an argument that changes the return type. Both
call one shared preparation function for validation, joining, filtering,
suppression, rate calculation, rounding, scale and labels, so the two versions
of a map cannot disagree.

### Supporting functions

- `icb_boundaries()`: the boundaries as a plain `sf` object.
- `check_areas()`: reports matched, unmatched and duplicated codes.

## Disclosure control

- Defaults: suppress counts below **7**, round counts to the nearest **5**.
- Both are configurable once per session with
  `options(mapsmapsmaps.suppress_below = 7, mapsmapsmaps.round_to = 5)`,
  and per call with function arguments, which win. The defaults live in one
  constant.
- Opting out is explicit: `suppress_below = NULL`, `round_to = NULL`.
- Zeros are suppressed by default; configurable.
- Order of operations in the shared preparation function:
  1. suppress, using exact counts;
  2. calculate rates and proportions from exact counts;
  3. round counts;
  4. only then pass anything to leaflet or ggplot2.
  Exact counts never reach a mapping function.
- For `flag`-style proportions, suppression considers the numerator, the
  denominator and their difference. For rates against resident population,
  only the numerator.
- No secondary suppression. Document that a suppressed value may be
  recoverable by subtraction from a published total.
- `icb_map()` and `icb_plot()` also suppress data that did not come from
  `count_postcodes()`. Where only a percentage is supplied they cannot tell;
  warn, and accept a denominator.

## Rules that must hold

**Privacy**

1. Postcodes are matched locally. Never send them to a web API, including
   postcodes.io.
2. Never print postcodes or patient IDs in messages, warnings or errors.
3. Apply suppression and rounding before building any output. ggplot objects
   and leaflet HTML both carry their data, so a value hidden only by colour or
   label is still disclosed.
4. Calculate breaks and legend limits after suppression and rounding.

**Correctness**

1. Duplicate area codes are an error. Unmatched codes are listed.
2. Missing, suppressed and zero are three distinct states, in both the legend
   and the labels.
3. Always report the boundary vintage used.
4. Warn in the docs that one trust's data mapped across an ICB partly shows
   its catchment: a low rate may mean patients go elsewhere.

## Data

| Need | Source | Ship or fetch |
|---|---|---|
| LSOA and MSOA boundaries, England, 2021 | ONS Open Geography Portal | Simplify and ship |
| LSOA and MSOA population-weighted centroids, 2021 | ONS Open Geography Portal | Ship |
| LSOA to sub-ICB to ICB, April 2026 | ONS | Ship |
| Postcode to LSOA and MSOA, with coordinates and termination dates | ONS National Statistics Postcode Lookup (NSPL), latest release | Download once, slim down and cache, or local file |
| MSOA names | House of Commons Library | Ship |
| Resident population, total and broad age bands (0–17, 18–64, 65+) | ONS small-area estimates, latest release | Ship |

- Stored data uses one documented CRS; transform to WGS 84 (EPSG:4326) for
  leaflet.
- LSOA names: parent MSOA's friendly name plus the LSOA's ONS suffix, for
  example "<MSOA name> 018C".
- MSOAs crossing an ICB or sub-ICB boundary: test for them. If any exist,
  assign each wholly to the area holding most of its population, and list
  them in a message.
- Licences: record the terms and required attribution for every bundled
  dataset.
- `data-raw/` checks: every LSOA in England has one ICB, one sub-ICB and one
  parent MSOA.

## Leaflet notes

- Background tiles are off by default: they need internet access and reveal
  the area being viewed to the tile provider.
- Maps must work with no tiles at all, as hospital networks may block them.
- Saved HTML files can be shared, so privacy rule 3 matters most here.

## Existing work

| Package | Use |
|---|---|
| boundr (MIT) | Candidate for fetching boundaries in `data-raw/`. |
| BSol.mapR | Closest equivalent; Birmingham and Solihull only, tmap. Interface ideas. |
| epiviz (MIT) | `epi_map()` has ggplot and leaflet output. Drawing code reference. |
| geographr (MIT) | Newest ICB lookup is April 2024; do not use for ICBs. |
| NHSRpostcodetools | Do not use with patient data: it calls postcodes.io. |

## Order of work

1. `data-raw/` scripts, with checks.
2. `count_postcodes()`, with tests using made-up records only.
3. Shared preparation function, including suppression, rates and rounding.
4. `icb_map()`, then `icb_plot()`.
5. README and a vignette using synthetic data.

## First version is done when

- The example at the top works for an ICB and for a sub-ICB, at LSOA and MSOA
  level, and with a distance limit from a site.
- Mapping works offline, and counting works offline given a local lookup.
- Tests search the leaflet widget and the ggplot object and find no
  suppressed or unrounded values.
- Tests confirm that no message or error contains a postcode or patient id.
- `R CMD check` passes with no errors or warnings.

## Out of scope for now

Wards, mapping Wales, Scotland and Northern Ireland, older ICB vintages,
trust-level maps, Shiny modules, drive-time or catchment modelling, secondary
suppression, age standardisation, and statistical smoothing.
