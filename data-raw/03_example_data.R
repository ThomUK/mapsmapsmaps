# Build the made-up example datasets: example_appointments and example_lookup.
#
# Run from the package root after building the postcode lookup with
# mmm_download_postcode_lookup() (or point `lookup` below at an NSPL file):
#   source("data-raw/03_example_data.R")
#
# Everything about the "patients" is invented: ids, dates, attendance. The
# postcodes are real postcodes picked at random, weighted towards none in
# particular, so the data looks like real addresses without being anyone's.

pkgload::load_all(quiet = TRUE)
set.seed(20261218)

lk <- get_lookup()
geo <- sf::st_drop_geometry(geo_lsoa)

live_in <- function(icbs) {
  lk[lk$live & lk$ctry == "E" & !is.na(lk$lsoa21cd) &
       lk$lsoa21cd %in% geo$lsoa21cd[geo$icb26cd %in% icbs], ]
}
notts <- live_in("E54000060")
neighbours <- live_in(c("E54000058", "E54000015", "E54000013", "E54000061"))

# 6,000 made-up patients: most live in Nottinghamshire, some in
# neighbouring ICBs, three in Wales or Scotland.
n_patients <- 6000
home <- rbind(
  notts[sample(nrow(notts), 5700, replace = TRUE), ],
  neighbours[sample(nrow(neighbours), 297, replace = TRUE), ],
  lk[match(c("CF101EP", "EH11YZ", "LL573BU"), lk$pcd), ]
)
stopifnot(nrow(home) == n_patients, !anyNA(home$pcd))

patients <- data.frame(
  patient_id = sprintf("P%06d", sample(100000:999999, n_patients)),
  pcd = home$pcd,
  east = home$east,
  north = home$north
)

# 1 to 6 booked appointments each.
n_appts <- sample(1:6, n_patients, replace = TRUE, prob = c(0.2, 0.2, 0.2, 0.15, 0.15, 0.1))
appts <- patients[rep(seq_len(n_patients), n_appts), ]

# Did-not-attend: more likely nearer the city centre, so the map has a
# pattern to show. Entirely invented.
centre <- lk[lk$pcd == "NG12DH", c("east", "north")]
km <- sqrt((appts$east - centre$east)^2 + (appts$north - centre$north)^2) / 1000
p_dna <- 0.05 + 0.10 * exp(-km / 8)
dna <- stats::runif(nrow(appts)) < p_dna

# Postcodes written the way real systems hold them: mixed case and spacing.
pretty <- function(p) paste(substr(p, 1, nchar(p) - 3), substr(p, nchar(p) - 2, nchar(p)))
postcode <- pretty(appts$pcd)
messy <- sample(length(postcode), 300)
postcode[messy[1:150]] <- tolower(postcode[messy[1:150]])
postcode[messy[151:300]] <- gsub(" ", "", postcode[messy[151:300]])

example_appointments <- data.frame(
  appointment_id = sprintf("A%07d", seq_along(postcode)),
  patient_id = appts$patient_id,
  postcode = postcode,
  appointment_date = as.Date("2026-04-01") +
    sample(0:182, length(postcode), replace = TRUE),
  dna = dna,
  stringsAsFactors = FALSE
)

# A few rows with the problems real data has.
bad <- sample(nrow(example_appointments), 7)
example_appointments$postcode[bad] <- c(NA, "", "ZZ99 3VZ", "ZZ99 3VZ", "NG1", "UNKNOWN", "XX1 1XX")
example_appointments <- example_appointments[order(example_appointments$appointment_date,
                                                   example_appointments$appointment_id), ]
example_appointments$appointment_id <- sprintf("A%07d", seq_len(nrow(example_appointments)))
rownames(example_appointments) <- NULL
example_appointments <- tibble::as_tibble(example_appointments)

# Lookup holding only the postcodes above, plus Nottingham City Hospital
# (NG5 1PB) to use as a `site`.
keep <- unique(c(mmm_normalise_postcode(example_appointments$postcode), "NG51PB"))
example_lookup <- lk[lk$pcd %in% keep, ]
rownames(example_lookup) <- NULL

usethis::use_data(example_appointments, example_lookup, overwrite = TRUE, compress = "xz")
