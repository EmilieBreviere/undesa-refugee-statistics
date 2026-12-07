# Refugee flows vs change in stock, 1962-2025

`refugee_flows_vs_stocks.R` compares for every country and year the change in stock of refugees, asylum-seekers and other people in need of protection (OIP) and the net flow of these populations. 

## Data sources

| Source | Where to find it | Used for |
|---|---|---|
| `refugees::population` | UNHCR R package [`refugees`](https://cran.r-project.org/package=refugees) (Refugee Data Finder), version 2026.6.1 or later | Year-end stocks and refugee returns |
| `refugees::flows` | Same package (UNHCR forced displacement flow dataset) | New arrivals |
| `ResettlementRefugeesUNHCR.csv` | [UNHCR Refugee Data Portal](https://refugeedata.unhcr.org/en/), UNHCR-assisted resettlement | Resettlement departures (country left and resettlement country) |

To run the script, `ResettlementRefugeesUNHCR.csv` is needed in the working directory. The latest version of the R package is downloaded in the script. 

## Stock

The stock has two sides for each country, both measured at year-end:

| Column | Definition |
|---|---|
| `hosted` | Refugees + asylum-seekers + OIP living in the country (country of asylum = the country) |
| `abroad` | Refugees + asylum-seekers + OIP who are nationals of the country, living elsewhere (country of origin = the country) |
| `stock_change` | Change in (`hosted` − `abroad`) from the previous year-end |

Not included in the stock: returned refugees, IDPs, returned IDPs, stateless persons, others of concern (OOC).

## Inflows (movement into the country)

| Flow | Population types | Population description | Source and field | Years | Column |
|---|---|---|---|---|---|
| Refugee arrivals | **REF** (before 2000), **GRP**, **TMP** | Before 2000, the REF code is used for the refugee population as a whole. From 2000, refugees are split into two groups: prima facie/group recognition (GRP) and temporary protection refugees (TMP) | `flows$refugees`, where asylum = the country | REF 1962 to 1999, GRP 2000 onwards, TMP 2011 onwards | `arr_in` |
| Asylum-seeker arrivals | **ASY**, **ASR** | New individual asylum applications (appeals and repeat claims excluded for deduplication), plus asylum-seekers registered by UNHCR | `flows$asylum_seekers`, where asylum = the country | ASY 1970 onwards (37 mainly high-income countries), 2000 onwards (all), ASR 2021 onwards | `arr_in` |
| Refugee-like arrivals | **ROC** | New arrivals of people outside their country for refugee reasons without formal status | `flows$refugee_like`, where asylum = the country | 1990 onwards | `arr_in` |
| OIP arrivals | **OIP** | People in need of international protection who are not refugees or asylum-seekers (e.g. many Venezuelans abroad) | `flows$oip`, where asylum = the country | 2018 onwards | `arr_in` |
| Own nationals returning home | Returned refugees | Refugees from this country who returned home during the year | `population$returned_refugees`, where origin = the country | 1965 onwards | `ret_home` |
| Resettlement arrivals | UNHCR-assisted resettlement | Refugees resettled to this country from another host country through UNHCR | `ResettlementRefugeesUNHCR.csv`, Departures, where resettlement country = the country | 2003 onwards | `rst_in` |

**Inflow** = `arr_in` + `ret_home` + `rst_in`

## Outflows (movement out of the country)

| Flow | Population types | Population description | Source and field | Years | Column |
|---|---|---|---|---|---|
| Own nationals arriving elsewhere | **REF, GRP, TMP, ASY, ASR, ROC, OIP** | Nationals of this country newly arriving in another country in any of these groups | All four `flows` columns, where origin = the country | 1962 onwards | `arr_out` |
| Refugees going home from the country | Returned refugees | Refugees hosted by this country who returned to their own country | `population$returned_refugees`, where asylum = the country | 1965 onwards | `ret_from` |
| Resettlement departures | UNHCR-assisted resettlement | Refugees hosted by this country resettled to a third country through UNHCR | `ResettlementRefugeesUNHCR.csv`, Departures, where country left = the country | 2003 onwards | `rst_out` |

**Outflow** = `arr_out` + `ret_from` + `rst_out`

**Net flow** = inflow − outflow

Every movement is counted once as an inflow (where the person arrives) and once as an outflow (where they leave), so net flows add up to zero worldwide in every year. The script stops with an error if they don't.

## Not included

| What | Why |
|---|---|
| Resettlement outside UNHCR (e.g. private sponsorship) and all resettlement before 2003 | The only published sources (`refugees::solutions`, RASP on the portal) record the resettlement country but not the country left, so the matching outflow can't be placed |


## Outputs

The script saves its outputs in the `output` folder (created if it doesn't exist).

| File | Contents |
|---|---|
| `refugee_flows_vs_stocks.csv` | One row per country and year, 1962-2025, with the columns described above |
| `refugee_flows_vs_stocks.pdf` | One chart per country, alphabetical: change in stock, net flow, inflows and outflows (-) |
| `refugee_flows_vs_stocks_selected_countries.pdf` | The 10 largest hosts and 10 largest countries of origin (by average year-end stock from 1990 to 2025)|

## Notes

1. **Important to include GRP, TMP and ASR.** From 2000, GRP and TMP replace REF (REF has no rows after 1999), and ASR is separate from ASY. Dropping them as "sub-categories" loses 28.3 million of the 78.0 million arrivals in 2000-2025
2. **Recording +1 in home country and -1 for host country.** The return should be accounted for as +1 for the home country and -1 for the host country it leaves. Same for arrivals (+1 where they arrive, -1 for the country of origin) and resettlement (+1 for the resettlement country, -1 for the country left).
3. **World net flow should be 0 every year.** Net flows summed over all countries should be zero each year.
4. **Not including OOC because they have no flows** refugees + asylum-seekers + OIP. "Others of concern" have no flows, so including them creates gaps (e.g. 798,000 Afghans in Pakistan added in 2024 with no matching flow).

## Why stocks and flows don't match exactly

- Certain events lead to the stock changing without individuals moving (naturalisation, cessation, revisions of estimates, and people already in the country being registered or recognised for the first time) 
- Examples of registration exercises leading to changes in the stock but not in the flows: 
  - Pakistan 2007: registration cards were issued to Afghans already living in Pakistan. Pakistan's stock rose by 983,000 even though its net flow was -380,000, and Afghanistan's stock abroad grew by about 950,000 with no matching departures.
  - Iran 2022: a headcount counted Afghans already in Iran. Iran's stock rose by 2.6 million against a net flow of +388,000. Afghanistan's stock change was -3.0 million against a net flow of -811,000.
- Some movements are harder to record and therefore not tracked such as departures of asylum-seekers and OIP and resettlement outside UNHCR.

