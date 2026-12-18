# Build the package's internal datasets (R/sysdata.rda) from data-raw/sources/.
#
# Run from the package root after 01_download_sources.R:
#   source("data-raw/02_build_data.R")
#
# Stored CRS: British National Grid (EPSG:27700). mmm_icb_map() transforms to
# WGS 84 (EPSG:4326) for leaflet.

library(sf)

dir <- "data-raw/sources"
stopifnot(dir.exists(dir))
sf_use_s2(FALSE)

check <- function(ok, what) {
  if (!isTRUE(all(ok))) stop("Check failed: ", what, call. = FALSE)
  message("ok: ", what)
}

# ---- Sources ---------------------------------------------------------------

lsoa_raw <- readRDS(file.path(dir, "lsoa21_bsc.rds"))
msoa_raw <- readRDS(file.path(dir, "msoa21_bsc.rds"))
nhs <- readRDS(file.path(dir, "lsoa21_sicbl26_icb26.rds"))
msoa_names <- as.data.frame(readr::read_csv(
  file.path(dir, "msoa_names.csv"), col_types = readr::cols(.default = "c"),
  locale = readr::locale(encoding = "UTF-8")
))
pop <- readxl::read_excel(file.path(dir, "lsoa_population.xlsx"),
                          sheet = "Mid-2025 LSOA 2021", skip = 3)

nspl_files <- utils::unzip(file.path(dir, "NSPL_NOV_2026.zip"), list = TRUE)$Name
nspl_files <- grep("^Data/multi_csv/.*\\.csv$", nspl_files, value = TRUE)
nspl_cols <- c("pcds", "doterm", "usrtypind", "east1m", "north1m",
               "lsoa21cd", "msoa21cd", "ctry26cd")
nspl <- do.call(rbind, lapply(nspl_files, function(f) {
  x <- utils::read.csv(unz(file.path(dir, "NSPL_NOV_2026.zip"), f),
                       colClasses = "character")
  x[nspl_cols]
}))
nspl_e <- nspl[startsWith(nspl$lsoa21cd, "E01"), ]

# ---- LSOA to MSOA ----------------------------------------------------------

lsoa_msoa <- unique(nspl_e[c("lsoa21cd", "msoa21cd")])
check(!anyDuplicated(lsoa_msoa$lsoa21cd), "each LSOA has one parent MSOA")

# ---- Area centres: mean of live residential postcodes ----------------------
# ONS no longer publishes 2021 population-weighted centroids on the Open
# Geography Portal, so each area's centre is the mean position of its live
# small-user (mostly residential) postcodes. Falls back to all postcodes.

centre_of <- function(pc, code_col) {
  live <- pc[pc$doterm == "" & pc$usrtypind == "0" & pc$east1m != "", ]
  agg <- function(x) {
    stats::aggregate(
      cbind(ctr_e = as.numeric(x$east1m), ctr_n = as.numeric(x$north1m)),
      by = list(code = x[[code_col]]), FUN = mean
    )
  }
  res <- agg(live)
  missing <- setdiff(unique(pc[[code_col]]), res$code)
  if (length(missing)) {
    res <- rbind(res, agg(pc[pc[[code_col]] %in% missing & pc$east1m != "", ]))
  }
  res
}
ctr_lsoa <- centre_of(nspl_e, "lsoa21cd")
ctr_msoa <- centre_of(nspl_e, "msoa21cd")

# ---- Population ------------------------------------------------------------

sum_cols <- function(pattern) {
  rowSums(pop[grep(pattern, names(pop))])
}
pop_df <- data.frame(
  lsoa21cd = pop[["LSOA 2021 Code"]],
  pop_total = pop[["Total"]],
  pop_0_15 = sum_cols("^[FM]0 to 15$"),
  pop_16_64 = sum_cols("^[FM](16 to 29|30 to 44|45 to 64)$"),
  pop_65_plus = sum_cols("^[FM]65 and over$")
)
pop_df <- pop_df[startsWith(pop_df$lsoa21cd, "E01"), ]
check(with(pop_df, pop_0_15 + pop_16_64 + pop_65_plus == pop_total),
      "population age bands sum to total")

# ---- LSOA table ------------------------------------------------------------

lsoa <- lsoa_raw[c("LSOA21CD", "LSOA21NM")]
names(lsoa)[1:2] <- c("lsoa21cd", "lsoa21nm")
lsoa <- st_transform(lsoa, 27700)
lsoa <- st_make_valid(lsoa)

lsoa <- merge(lsoa, lsoa_msoa, by = "lsoa21cd", all.x = TRUE)
lsoa <- merge(lsoa, data.frame(
  lsoa21cd = nhs$LSOA21CD, sicbl26cd = nhs$SICBL26CD, icb26cd = nhs$ICB26CD
), by = "lsoa21cd", all.x = TRUE)
lsoa <- merge(lsoa, setNames(ctr_lsoa, c("lsoa21cd", "ctr_e", "ctr_n")),
              by = "lsoa21cd", all.x = TRUE)
lsoa <- merge(lsoa, pop_df, by = "lsoa21cd", all.x = TRUE)

check(nrow(lsoa) == 33755, "33,755 LSOAs in England")
check(!anyDuplicated(lsoa$lsoa21cd), "LSOA codes are unique")
check(!is.na(lsoa$msoa21cd), "every LSOA has a parent MSOA")
check(!is.na(lsoa$sicbl26cd), "every LSOA has one sub-ICB")
check(!is.na(lsoa$icb26cd), "every LSOA has one ICB")
check(!is.na(lsoa$ctr_e), "every LSOA has a centre")
check(!is.na(lsoa$pop_total), "every LSOA has a population")
check(nrow(nhs) == 33755 && !anyDuplicated(nhs$LSOA21CD),
      "NHS lookup has one row per LSOA")
check(all(st_is_valid(lsoa)), "LSOA geometries are valid")

# ---- MSOA table ------------------------------------------------------------

# MSOAs crossing a sub-ICB (and so possibly an ICB) boundary. Each is assigned
# wholly to the area holding most of its population.
msoa_split <- stats::aggregate(
  pop_total ~ msoa21cd + sicbl26cd + icb26cd,
  data = st_drop_geometry(lsoa), FUN = sum
)
msoa_split <- msoa_split[order(msoa_split$msoa21cd, -msoa_split$pop_total), ]
crossing <- unique(msoa_split$msoa21cd[duplicated(msoa_split$msoa21cd)])
message(length(crossing), " MSOAs cross a sub-ICB boundary")
msoa_nhs <- msoa_split[!duplicated(msoa_split$msoa21cd),
                       c("msoa21cd", "sicbl26cd", "icb26cd")]
msoa_nhs$crosses_boundary <- msoa_nhs$msoa21cd %in% crossing

msoa_pop <- stats::aggregate(
  cbind(pop_total, pop_0_15, pop_16_64, pop_65_plus) ~ msoa21cd,
  data = st_drop_geometry(lsoa), FUN = sum
)

msoa <- msoa_raw[c("MSOA21CD", "MSOA21NM")]
names(msoa)[1:2] <- c("msoa21cd", "msoa21nm")
msoa <- st_transform(msoa, 27700)
msoa <- st_make_valid(msoa)
msoa <- merge(msoa, data.frame(
  msoa21cd = msoa_names$msoa21cd, msoa_name = msoa_names$msoa21hclnm
), by = "msoa21cd", all.x = TRUE)
msoa <- merge(msoa, msoa_nhs, by = "msoa21cd", all.x = TRUE)
msoa <- merge(msoa, setNames(ctr_msoa, c("msoa21cd", "ctr_e", "ctr_n")),
              by = "msoa21cd", all.x = TRUE)
msoa <- merge(msoa, msoa_pop, by = "msoa21cd", all.x = TRUE)

check(nrow(msoa) == length(unique(lsoa$msoa21cd)),
      "MSOA boundaries match the LSOAs' parent MSOAs")
check(!anyDuplicated(msoa$msoa21cd), "MSOA codes are unique")
check(!is.na(msoa$msoa_name), "every MSOA has a friendly name")
check(!is.na(msoa$icb26cd), "every MSOA has an ICB")
check(all(st_is_valid(msoa)), "MSOA geometries are valid")

# ---- Friendly LSOA names ---------------------------------------------------
# Parent MSOA's House of Commons Library name plus the LSOA's ONS suffix,
# for example "Hillside 001A".

lsoa$lsoa_name <- paste(
  msoa$msoa_name[match(lsoa$msoa21cd, msoa$msoa21cd)],
  sub("^.* ", "", lsoa$lsoa21nm)
)
# House of Commons Library names are unique within a local authority but not
# nationally (there are four Alexandra Parks). Labels always show the code too.
dup_icb <- function(x, name) sum(duplicated(paste(x$icb26cd, x[[name]])))
message(dup_icb(st_drop_geometry(msoa), "msoa_name"),
        " MSOA names repeated within an ICB; ",
        dup_icb(st_drop_geometry(lsoa), "lsoa_name"),
        " LSOA names repeated within an ICB")

# ---- NHS areas -------------------------------------------------------------

icbs <- unique(nhs[c("ICB26CD", "ICB26CDH", "ICB26NM")])
sicbls <- unique(nhs[c("SICBL26CD", "SICBL26CDH", "SICBL26NM", "ICB26CD")])
nhs_areas <- rbind(
  data.frame(type = "icb", ons_code = icbs$ICB26CD, ods_code = icbs$ICB26CDH,
             name = icbs$ICB26NM, icb26cd = icbs$ICB26CD),
  data.frame(type = "sicbl", ons_code = sicbls$SICBL26CD,
             ods_code = sicbls$SICBL26CDH, name = sicbls$SICBL26NM,
             icb26cd = sicbls$ICB26CD)
)
rownames(nhs_areas) <- NULL
check(!anyDuplicated(nhs_areas$ons_code), "NHS ONS codes are unique")
check(!anyDuplicated(toupper(nhs_areas$ods_code)), "NHS ODS codes are unique")
message(sum(nhs_areas$type == "icb"), " ICBs, ",
        sum(nhs_areas$type == "sicbl"), " sub-ICBs")

# ---- Save ------------------------------------------------------------------

col_order <- function(x, cols) x[c(cols, attr(x, "sf_column"))]
lsoa <- col_order(lsoa, c(
  "lsoa21cd", "lsoa_name", "msoa21cd", "sicbl26cd", "icb26cd",
  "ctr_e", "ctr_n", "pop_total", "pop_0_15", "pop_16_64", "pop_65_plus"
))
msoa <- col_order(msoa, c(
  "msoa21cd", "msoa_name", "sicbl26cd", "icb26cd", "crosses_boundary",
  "ctr_e", "ctr_n", "pop_total", "pop_0_15", "pop_16_64", "pop_65_plus"
))
lsoa <- lsoa[order(lsoa$lsoa21cd), ]
msoa <- msoa[order(msoa$msoa21cd), ]
rownames(lsoa) <- rownames(msoa) <- NULL

vintage <- list(
  boundaries = "LSOA and MSOA (December 2021), super generalised clipped (BSC)",
  nhs = "2026-04",
  nhs_label = "ICB and sub-ICB (April 2026)",
  population = "ONS mid-2025 small area population estimates (December 2026)",
  msoa_names = "House of Commons Library MSOA Names 2021, version 2.3",
  centres = "Mean of live residential postcodes, NSPL November 2026",
  postcodes = "NSPL November 2026"
)

geo_lsoa <- lsoa
geo_msoa <- msoa
usethis::use_data(geo_lsoa, geo_msoa, nhs_areas, vintage,
                  internal = TRUE, overwrite = TRUE, compress = "xz")
