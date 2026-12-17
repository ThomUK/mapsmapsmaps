# Made-up test data only. Postcodes here are invented ("TQ" + number) and
# mapped to real LSOAs through a fake lookup, so tests never need the real
# NSPL and never use real addresses.

notts_lsoas <- function() {
  g <- sf::st_drop_geometry(geo_lsoa)
  g[g$icb26cd == "E54000060", ]
}

# Fake lookup: one invented postcode per Nottinghamshire LSOA, plus a Welsh
# postcode and a terminated one.
fake_lookup <- function() {
  g <- notts_lsoas()
  n <- nrow(g)
  pcd <- sprintf("TQ%d%d%s", (seq_len(n) - 1) %/% 100 + 1, ((seq_len(n) - 1) %/% 10) %% 10,
                 vapply(seq_len(n) - 1, function(i) paste0(LETTERS[i %% 10 + 1], LETTERS[i %/% 10 %% 26 + 1]), ""))
  lk <- data.frame(
    pcd = pcd, lsoa21cd = g$lsoa21cd, ctry = "E",
    east = as.integer(g$ctr_e), north = as.integer(g$ctr_n), live = TRUE
  )
  lk$live[2] <- FALSE
  rbind(lk, data.frame(pcd = "CF991ZZ", lsoa21cd = "W01001234", ctry = "W",
                       east = 318000L, north = 176000L, live = TRUE))
}

# Pretty form of an invented postcode, e.g. "TQ10AA" -> "tq1 0aa".
pretty_pc <- function(x) tolower(paste(substr(x, 1, nchar(x) - 3), substr(x, nchar(x) - 2, nchar(x))))

# Collect every message, warning and error produced by `expr`.
conditions_text <- function(expr) {
  out <- character()
  withCallingHandlers(
    tryCatch(expr, error = function(e) out <<- c(out, conditionMessage(e))),
    message = function(m) {
      out <<- c(out, conditionMessage(m))
      invokeRestart("muffleMessage")
    },
    warning = function(w) {
      out <<- c(out, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  paste(cli::ansi_strip(out), collapse = "\n")
}
