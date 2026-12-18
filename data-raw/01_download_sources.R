# Download the source data used to build the package's bundled datasets.
#
# Run from the package root:  source("data-raw/01_download_sources.R")
# Files are saved to data-raw/sources/, which is not committed.
#
# Sources (see inst/DATA-LICENCES.md for licences and attribution):
# - ONS Open Geography Portal: LSOA and MSOA (Dec 2021) super generalised
#   clipped boundaries (BSC); LSOA (2021) to SICBL to ICB (April 2026) lookup;
#   National Statistics Postcode Lookup (NSPL), November 2026.
# - ONS: LSOA mid-2025 population estimates by broad age.
# - House of Commons Library: MSOA Names 2021, version 2.3.

dir <- "data-raw/sources"
dir.create(dir, showWarnings = FALSE, recursive = TRUE)
options(timeout = 3600)

arcgis <- "https://services1.arcgis.com/ESMARspQHYMw9BZ9/arcgis/rest/services"

# Page through an ArcGIS feature service layer and return everything.
fetch_layer <- function(service, where = "1=1", geometry = TRUE, page = 1000) {
  base <- sprintf("%s/%s/FeatureServer/0/query", arcgis, service)
  out <- list()
  offset <- 0
  repeat {
    url <- paste0(
      base, "?where=", utils::URLencode(where, reserved = TRUE),
      "&outFields=*&outSR=4326&f=geojson",
      "&returnGeometry=", tolower(geometry),
      "&resultOffset=", offset, "&resultRecordCount=", page
    )
    tmp <- tempfile(fileext = ".geojson")
    utils::download.file(url, tmp, quiet = TRUE, mode = "wb")
    chunk <- sf::st_read(tmp, quiet = TRUE)
    if (nrow(chunk) == 0) break
    out[[length(out) + 1]] <- chunk
    offset <- offset + nrow(chunk)
    message(service, ": ", offset)
    if (nrow(chunk) < page) break
  }
  res <- do.call(rbind, out)
  if (!geometry) res <- sf::st_drop_geometry(res)
  res
}

lsoa <- fetch_layer("LSOA_2021_EW_BSC_V4_RUC", "LSOA21CD LIKE 'E%'")
saveRDS(lsoa, file.path(dir, "lsoa21_bsc.rds"))

msoa <- fetch_layer("MSOA_2021_EW_BSC_V3_RUC", "MSOA21CD LIKE 'E%'")
saveRDS(msoa, file.path(dir, "msoa21_bsc.rds"))

lookup <- fetch_layer("LSOA21_SICBL26_ICB26_NHSER26_LAD26", geometry = FALSE)
saveRDS(lookup, file.path(dir, "lsoa21_sicbl26_icb26.rds"))

utils::download.file(
  "https://houseofcommonslibrary.github.io/msoanames/MSOA-Names-Latest2.csv",
  file.path(dir, "msoa_names.csv"), mode = "wb"
)

utils::download.file(
  paste0(
    "https://www.ons.gov.uk/file?uri=/peoplepopulationandcommunity/",
    "populationandmigration/populationestimates/datasets/",
    "lowersuperoutputareamidyearpopulationestimatesnationalstatistics/",
    "mid2025includingrevisedmid2022tomid2024dec2026/sapelsoabroadage202222025.xlsx"
  ),
  file.path(dir, "lsoa_population.xlsx"), mode = "wb"
)

# NSPL November 2026 (about 185 MB). Used here only to derive area centres;
# users download it separately with mapsmapsmaps::mmm_download_postcode_lookup().
utils::download.file(
  "https://www.arcgis.com/sharing/rest/content/items/e1091ffdb7cd4755adf3d3fe48e4ebde/data",
  file.path(dir, "NSPL_NOV_2026.zip"), mode = "wb"
)
