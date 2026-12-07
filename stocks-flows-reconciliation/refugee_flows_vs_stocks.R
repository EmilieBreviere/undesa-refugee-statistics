# Refugee flows and change in stock, 1962-2025.

#   stock   = refugees + asylum-seekers + OIP (no OOC)
#   inflow  = arrivals into the country + own nationals returning home + UNHCR-assisted resettlement arrivals
#   outflow = own nationals arriving elsewhere + refugees returning home from the country + UNHCR-assisted resettlement departures from the country

# ==== 1. DATA SOURCES ========================================================================================
 
# refugees package (needs version 2026.6.1 or later (data to 2025))
if (!requireNamespace("refugees", quietly = TRUE) || packageVersion("refugees") < "2026.6.1")
  install.packages("refugees", type = "source", repos = "https://cloud.r-project.org")
if (packageVersion("refugees") < "2026.6.1")
  stop("refugees package is ", packageVersion("refugees"), ", restart R and run the script again (needs 2026.6.1)")
library(refugees)
to_number <- function(x) { x <- suppressWarnings(as.numeric(x)); ifelse(is.na(x), 0, x) }

# --- Stocks and returns: UNHCR R package "refugees", dataset `population` (year-end stocks) ---
# Used for: stock (hosted / abroad) and refugee returns (inflow to home country, outflow from asylum country)
stocks_data <- subset(refugees::population, year %in% 1961:2025)  # not using 2026 as it is mid-year only 
stocks_data$stock   <- to_number(stocks_data$refugees) + to_number(stocks_data$asylum_seekers) +
                       to_number(stocks_data$oip)
stocks_data$returns <- to_number(stocks_data$returned_refugees) # returned refugees 

# --- Arrivals: UNHCR R package "refugees", dataset `flows` (new arrivals during the year) ---
# Used for: inflow to the asylum country, outflow from the country of origin
arrivals_data <- subset(refugees::flows, year %in% 1961:2025)
arrivals_data$arrivals <- to_number(arrivals_data$refugees) +       # REF, GRP and TMP arrivals
                          to_number(arrivals_data$asylum_seekers) + # ASY and ASR arrivals
                          to_number(arrivals_data$refugee_like) +   # ROC arrivals
                          to_number(arrivals_data$oip)              # OIP arrivals

# --- Resettlement: UNHCR Refugee Data Portal, file ResettlementRefugeesUNHCR.csv ---
# Used for: inflow to the resettlement country, outflow from the country left.
# UNHCR-assisted departures are the only resettlement data that record both ends of the move
# (country left = ref_area_adm0, resettlement country = area_rst_adm0). Full years only (December), 2003-2025.
resettlement_csv  <- read.csv("ResettlementRefugeesUNHCR.csv", stringsAsFactors = FALSE)
resettlement_csv  <- subset(resettlement_csv, data_series_breakdown1L1_label == "Departures" &
                                              substr(time_period, 6, 7) == "12")
resettlement_data <- data.frame(year              = as.integer(substr(resettlement_csv$time_period, 1, 4)),
                                country_left      = resettlement_csv$ref_area_adm0,
                                country_resettled = resettlement_csv$area_rst_adm0,
                                resettled         = to_number(resettlement_csv$obs_value))
resettlement_data <- subset(resettlement_data, year %in% 1961:2025)

# ==== 2. COUNTRY-YEAR TABLE =================================================================================
# Sum a column by country (as origin or as destination) and year
sum_by_country <- function(d, side, col, name)
  setNames(aggregate(d[col], list(d[[side]], d$year), sum), c("iso", "year", name))
all_isos <- unique(c(stocks_data$coo_iso, stocks_data$coa_iso, arrivals_data$coo_iso, arrivals_data$coa_iso,
                     resettlement_data$country_left, resettlement_data$country_resettled))
country_year <- Reduce(function(a, b) merge(a, b, all = TRUE), list(
  expand.grid(iso = all_isos, year = 1961:2025, stringsAsFactors = FALSE),
  # stocks
  sum_by_country(stocks_data,       "coa_iso",           "stock",     "hosted"),
  sum_by_country(stocks_data,       "coo_iso",           "stock",     "abroad"),
  # inflows
  sum_by_country(arrivals_data,     "coa_iso",           "arrivals",  "arr_in"),
  sum_by_country(stocks_data,       "coo_iso",           "returns",   "ret_home"),
  sum_by_country(resettlement_data, "country_resettled", "resettled", "rst_in"),
  # outflows
  sum_by_country(arrivals_data,     "coo_iso",           "arrivals",  "arr_out"),
  sum_by_country(stocks_data,       "coa_iso",           "returns",   "ret_from"),
  sum_by_country(resettlement_data, "country_left",      "resettled", "rst_out")))
country_year[is.na(country_year)] <- 0
country_year <- country_year[order(country_year$iso, country_year$year), ]

country_year$inflow       <- country_year$arr_in  + country_year$ret_home + country_year$rst_in
country_year$outflow      <- country_year$arr_out + country_year$ret_from + country_year$rst_out
country_year$net_flow     <- country_year$inflow - country_year$outflow
country_year$stock_change <- ave(country_year$hosted - country_year$abroad, country_year$iso,
                                 FUN = function(s) c(NA, diff(s)))
country_year <- subset(country_year, year >= 1962)   # 1961 only needed for the first stock change

# Check: every movement leaves one country and enters another, so world net flow is zero each year
stopifnot(all(abs(tapply(country_year$net_flow, country_year$year, sum)) < 1))
dir.create("output", showWarnings = FALSE)   # all outputs are saved in the output folder
write.csv(country_year, "output/refugee_flows_vs_stocks.csv", row.names = FALSE)

# ==== 3. CHARTS =============================================================================================
# One page per country, in alphabetical order
library(ggplot2)
country_names <- c(setNames(countries$name, countries$iso_code), UNK = "Unknown (UNK)", UKN = "Unknown (UKN)", STA = "Stateless (STA)")
country_year$country <- ifelse(is.na(country_names[country_year$iso]), country_year$iso, country_names[country_year$iso])
line_colours <- c("Change in stock" = "grey45", "Net flows (inflows - outflows)" = "red",
                  "Inflows" = "#F5C400", "Outflows (-)" = "blue")
# Circled notes on the stock-change line: counting changes that are not movements
# dx (years) and dy (people) move the label away from the circle, hjust 0 = left, 0.5 = centred, 1 = right-aligned
notes <- data.frame(iso   = c("AFG", "AFG", "IRN"),
                    year  = c(2007, 2022, 2022),
                    label = c("Pakistan issues registration cards", "Iran headcount", "Iran headcount"),
                    dx    = c(0, -2, -2),
                    dy    = c(-450000, 0, 0),
                    hjust = c(0.5, 1, 1))
# Draw one page per country into a PDF
draw_pdf <- function(isos, file, titles = NULL) {
  tmp <- tempfile(fileext = ".pdf")
  cairo_pdf(tmp, width = 11, height = 8.5, onefile = TRUE)
  for (i in isos) {
    d <- country_year[country_year$iso == i, ]
    if (all(d[, c("inflow", "outflow", "stock_change")] == 0, na.rm = TRUE)) next
    l <- data.frame(year = d$year, value = c(d$stock_change, d$net_flow, d$inflow, -d$outflow),
                    line = factor(rep(names(line_colours), each = nrow(d)), names(line_colours)))
    n <- merge(notes[notes$iso == i, ], d[, c("year", "stock_change")])
    title <- paste0(d$country[1], " (", i, ")", if (!is.null(titles)) titles[[i]] else "")
    p <- ggplot(l, aes(year, value, colour = line, linetype = line, linewidth = line)) +
      geom_hline(yintercept = 0, colour = "grey70", linewidth = 0.3) + geom_line(na.rm = TRUE) +
      annotate("point", x = n$year, y = n$stock_change, shape = 1, size = 13, stroke = 1, colour = "black") +
      annotate("text", x = n$year + n$dx, y = n$stock_change + n$dy, label = n$label, hjust = n$hjust, size = 3.6) +
      scale_colour_manual(values = line_colours, name = NULL) +
      scale_linetype_manual(values = c("solid", "solid", "22", "22"), name = NULL) +
      scale_linewidth_manual(values = c(1.3, 1.1, 0.9, 0.9), name = NULL) +
      scale_x_continuous(breaks = seq(1960, 2025, 10)) + scale_y_continuous(labels = scales::comma) +
      labs(title = title, x = NULL, y = "People",
           caption = paste0("Source: UNHCR R package 'refugees' ", packageVersion("refugees"),
           " (population, flows) and Refugee Data Portal (UNHCR-assisted resettlement departures, from 2003).",
           "\nStock: refugees + asylum-seekers + OIP. Returns are recorded refugee returns only.")) +
      theme_minimal(base_size = 12) + guides(colour = guide_legend(nrow = 2)) +
      theme(legend.position = "bottom", legend.key.width = unit(1.4, "cm"), panel.grid.minor = element_blank(),
            plot.title = element_text(face = "bold"), plot.caption = element_text(hjust = 0, size = 8, colour = "grey40"))
    print(p)
  }
  dev.off()
  file.copy(tmp, file, overwrite = TRUE)   
}

# 1. every country, alphabetical
draw_pdf(unique(country_year$iso[order(country_year$country)]), "output/refugee_flows_vs_stocks.pdf")

# 2. selected countries: 10 largest hosts and 10 largest countries of origin since 1990,
#    ranked by average year-end stock 1990-2025 (unknown origin and stateless are not countries, so left out)
s90  <- subset(country_year, year >= 1990 & iso %in% countries$iso_code)
avg  <- function(col) sort(tapply(s90[[col]], s90$iso, mean), decreasing = TRUE)[1:10]
host <- names(avg("hosted")); orig <- names(avg("abroad"))
sel  <- unique(c(host, orig))
titles <- setNames(lapply(sel, function(i) paste0(", ",
  paste(c(if (i %in% host) paste0("host #", match(i, host)), if (i %in% orig) paste0("origin #", match(i, orig))),
        collapse = ", "))), sel)
draw_pdf(sel, "output/refugee_flows_vs_stocks_selected_countries.pdf", titles = titles)
