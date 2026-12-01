# *************************************************************************
#  Model ECO-IO-SBM-FULL, full ecological block (3 industries, fixed prices)
#  Model ECO-IO-SBM (3a) plus matter, durable goods, recycling, socio-economic stock, waste, reserves and resources
#  Sources: Godley & Lavoie, Monetary Economics, chapters 4 and 7;
#           IO core as in the Leeds lectures (IO-PC, IO-BMW);
#           ecological block as in the ECO-3IO-PC model (Florence keynote)
#  Author: Marco Veronese Passarella
#  Last change: 01/12/2026
# *************************************************************************

# Clear environment
rm(list = ls(all = TRUE))

# Set model parameters ####
nPeriods    <- 200         # Periods
nScenarios  <- 2           # 1 baseline, 2 higher government spending
shockStart  <- 101         # Period at which the shock hits
alpha10     <- 0.68        # Propensity to consume out of disposable income: autonomous component
alpha11     <- 4           # Propensity to consume out of disposable income: sensitivity to the interest rate
alpha2      <- 0.1         # Propensity to consume out of wealth
lambda10    <- 0.25        # Portfolio: autonomous share of bills
lambda11    <- 1           # Portfolio: sensitivity of bills to interest rate
lambdac     <- 0.2         # Cash to (lagged) consumption ratio
theta       <- 0.2         # Average tax rate on income
delta       <- 0.1         # Depreciation rate
gamma       <- 0.1         # Speed of adjustment of capital to its target
kappaj      <- c(0.8, 1.3, 0.3)       # Target capital-gross output ratios by industry, pre-warming values (agriculture, manufacturing, services)
omega1      <- 0.2         # Sensitivity of target capital to warming

# Input-output parameters ####
nIndustries <- 3           # Industries (agriculture, manufacturing, services)
pr          <- c(3.5, 5, 2.2)         # Labour productivity by industry
w           <- 1                       # Wage rate (uniform across industries)
betaC       <- c(0.15, 0.35, 0.50)    # Consumption shares by industry
betaI       <- c(0.20, 0.50, 0.30)    # Investment shares by industry
betaG       <- c(0.10, 0.30, 0.60)    # Government spending shares by industry
A  <- matrix(c(0.11, 0.12, 0.10,      # Technical coefficients
               0.21, 0.22, 0.20,      # (row: supplying industry; column: using industry)
               0.15, 0.18, 0.10), nrow = nIndustries, byrow = TRUE)
Leontief <- solve(diag(nIndustries) - A)   # (I - A)^-1, computed once (A is constant)

# Ecosystem parameters ####
eps_en      <- c(4, 3, 1.5)           # Energy intensity by industry (EJ per unit of output)
eta_en      <- c(0.12, 0.15, 0.18)    # Share of renewable energy by industry
beta_e0     <- 0.07        # Initial CO2 intensity of non-renewable energy (Gt per EJ)
g_beta_e    <- 0.01        # Rate of decline of CO2 intensity of non-renewable energy
tcre        <- 1.65 / 1000 # Transient climate response to cumulative carbon emissions (C per GtC)
fnc         <- 0.34        # Non-CO2 fraction of total anthropogenic forcing
car         <- 3.67        # Coefficient converting Gt of carbon into Gt of CO2
tau         <- tcre / ((1 - fnc) * car)  # Warming per Gt of cumulative CO2 emissions
temp0       <- 1.2         # Temperature anomaly at the start of the simulation (C)
mu_mat      <- c(0.2, 0.35, 0.05)     # Material intensity by industry (Gt per unit of output)
xi_dc       <- c(0.30, 0.80, 0.10)    # Share of consumption goods that are durable, by industry
zeta_dc     <- c(0.025, 0.035, 0.020) # Discard rate of durable goods, by industry
rho_dis     <- 0.5         # Recycling rate of discarded socio-economic stock
sigma_m     <- 0.0001      # Conversion rate of matter resources into reserves
sigma_e     <- 0.001       # Conversion rate of energy resources into reserves
Gbase       <- 20          # Government spending (baseline)
Gshock      <- 25          # Government spending (scenario 2)
q           <- 1           # Fiscal rule: share of the extra interest bill offset by lower spending
rbar        <- 0.02        # Fiscal rule: reference interest rate

# Create the variables as matrices [scenario, period], all starting at zero ####

# A) Households
YD    <- matrix(0, nScenarios, nPeriods)  # Disposable income
C     <- matrix(0, nScenarios, nPeriods)  # Consumption
alpha1<- matrix(0, nScenarios, nPeriods)  # Propensity to consume out of disposable income
V_h   <- matrix(0, nScenarios, nPeriods)  # Household wealth
H_h   <- matrix(0, nScenarios, nPeriods)  # Cash held by households
B_h   <- matrix(0, nScenarios, nPeriods)  # Bills held by households
M_h   <- matrix(0, nScenarios, nPeriods)  # Bank deposits held by households

# B) Firms
Y     <- matrix(0, nScenarios, nPeriods)  # Output / income (GDP)
WB    <- matrix(0, nScenarios, nPeriods)  # Wage bill
N     <- matrix(0, nScenarios, nPeriods)  # Employment
F_f   <- matrix(0, nScenarios, nPeriods)  # Firms' profits
I     <- matrix(0, nScenarios, nPeriods)  # Gross investment
K     <- matrix(0, nScenarios, nPeriods)  # Capital stock
omega <- matrix(1, nScenarios, nPeriods) # Climate factor on target capital (1 = no warming)
KT    <- matrix(0, nScenarios, nPeriods)  # Target capital stock
DA    <- matrix(0, nScenarios, nPeriods)  # Depreciation allowances
AF    <- matrix(0, nScenarios, nPeriods)  # Amortisation funds
L_d   <- matrix(0, nScenarios, nPeriods)  # Demand for bank loans

# Industry-level variables as arrays [scenario, period, industry] ####
d     <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Final demand by industry
x     <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Gross output
Nz    <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Employment by industry

# E) Ecosystem
EN    <- matrix(0, nScenarios, nPeriods)  # Total energy required for production
REN   <- matrix(0, nScenarios, nPeriods)  # Renewable energy
NEN   <- matrix(0, nScenarios, nPeriods)  # Non-renewable energy
beta_e<- matrix(beta_e0, nScenarios, nPeriods) # CO2 intensity of non-renewable energy
EMIS  <- matrix(0, nScenarios, nPeriods)  # CO2 emissions
EMISz <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # CO2 emissions by industry
CO2c  <- matrix(0, nScenarios, nPeriods)  # Cumulative CO2 emissions (since period 1)
TEMP  <- matrix(temp0, nScenarios, nPeriods)  # Atmospheric temperature anomaly
XMAT  <- matrix(0, nScenarios, nPeriods)  # Production of material goods
XDUR  <- matrix(0, nScenarios, nPeriods)  # Material content of durable consumption goods
MAT   <- matrix(0, nScenarios, nPeriods)  # Extracted matter
REC   <- matrix(0, nScenarios, nPeriods)  # Recycled socio-economic stock
DIS   <- matrix(0, nScenarios, nPeriods)  # Discarded socio-economic stock
DC    <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Stock of durable goods by industry
KH    <- matrix(0, nScenarios, nPeriods)  # Socio-economic stock
WA    <- matrix(0, nScenarios, nPeriods)  # Waste
K_m   <- matrix(6000,   nScenarios, nPeriods)  # Matter reserves
CONVm <- matrix(0,      nScenarios, nPeriods)  # Matter resources converted into reserves
RES_m <- matrix(388889, nScenarios, nPeriods)  # Matter resources
K_e   <- matrix(37000,  nScenarios, nPeriods)  # Energy reserves
CONVe <- matrix(0,      nScenarios, nPeriods)  # Energy resources converted into reserves
RES_e <- matrix(542000, nScenarios, nPeriods)  # Energy resources
CEN   <- matrix(0, nScenarios, nPeriods)  # Carbon mass of non-renewable energy
O2    <- matrix(0, nScenarios, nPeriods)  # Mass of oxygen

# C) Banks
L_s   <- matrix(0, nScenarios, nPeriods)  # Supply of bank loans
M_s   <- matrix(0, nScenarios, nPeriods)  # Supply of bank deposits
B_b   <- matrix(0, nScenarios, nPeriods)  # Bills held by banks (if < 0, CB advances)
F_b   <- matrix(0, nScenarios, nPeriods)  # Bank profits (distributed to households)

# D) Government and central bank
TAX   <- matrix(0, nScenarios, nPeriods)  # Taxes
DEF   <- matrix(0, nScenarios, nPeriods)  # Government deficit
B_s   <- matrix(0, nScenarios, nPeriods)  # Bills supplied by government
B_cb  <- matrix(0, nScenarios, nPeriods)  # Bills held by central bank
F_cb  <- matrix(0, nScenarios, nPeriods)  # Central bank profits
H_s   <- matrix(0, nScenarios, nPeriods)  # Cash supplied by central bank

# Exogenous variables as matrices (so they can take scenario-specific shocks) ####
G0  <- matrix(Gbase, nScenarios, nPeriods)  # Government spending, exogenous component
G   <- matrix(Gbase, nScenarios, nPeriods)  # Government spending
rb  <- matrix(0.02,  nScenarios, nPeriods)  # Interest rate on bills (policy rate)
rm  <- matrix(0.02,  nScenarios, nPeriods)  # Interest rate on deposits
rl  <- matrix(0.02,  nScenarios, nPeriods)  # Interest rate on loans

# Loop over scenarios ####
for (j in 1:nScenarios) {

  # Time loop
  for (i in 2:nPeriods) {

    # Shocks ####
    if (i >= shockStart && j == 2) G0[j, i] <- Gshock        # higher government spending

    # Solve the SIMULTANEOUS equations by iteration
    for (iter in 1:100) {

      # A) HOUSEHOLDS ####
      YD[j, i]   = WB[j, i] + F_f[j, i] - TAX[j, i] +
        rb[j, i - 1] * B_h[j, i - 1] + rm[j, i - 1] * M_h[j, i - 1] + F_b[j, i] # Disposable income (1)
      TAX[j, i]  = theta * (WB[j, i] + F_f[j, i] + F_b[j, i] + rb[j, i - 1] * B_h[j, i - 1] +
        rm[j, i - 1] * M_h[j, i - 1])                                        # Taxes on household income (2)
      V_h[j, i]  = V_h[j, i - 1] + (YD[j, i] - C[j, i])                     # Wealth accumulation (3)
      alpha1[j, i] = alpha10 - alpha11 * rb[j, i - 1]               # Propensity to consume and interest rate (4)
      C[j, i]    = alpha1[j, i] * YD[j, i] + alpha2 * V_h[j, i - 1]         # Consumption (5)
      H_h[j, i]  = lambdac * C[j, i - 1]                                    # Cash for transactions (6)
      B_h[j, i]  = V_h[j, i] * (lambda10 + lambda11 * rb[j, i])             # Demand for bills (7)
      M_h[j, i]  = V_h[j, i] - H_h[j, i] - B_h[j, i]                        # Deposits as buffer stock (8)

      # B) FIRMS ####
      Y[j, i]    = C[j, i] + I[j, i] + G[j, i]                              # GDP (9)
      N[j, i]    = sum(Nz[j, i, ])                                          # Employment (10)
      WB[j, i]   = w * N[j, i]                                              # Wage bill (11)
      F_f[j, i]  = Y[j, i] - WB[j, i] - AF[j, i] - rl[j, i - 1] * L_d[j, i - 1]  # Firms' profits = residual, all distributed (12)
      KT[j, i]   = omega[j, i] * sum(kappaj * x[j, i - 1, ])                       # Target capital (13)
      DA[j, i]   = delta * K[j, i - 1]                                      # Depreciation allowances (14)
      AF[j, i]   = DA[j, i]                                                 # Amortisation funds (15)
      I[j, i]    = gamma * (KT[j, i] - K[j, i - 1]) + DA[j, i]              # Gross investment (16)
      K[j, i]    = K[j, i - 1] + I[j, i] - DA[j, i]                         # Capital accumulation (17)
      L_d[j, i]  = L_d[j, i - 1] + I[j, i] - AF[j, i]                       # Loans fund net investment   (18)

      # INDUSTRIAL STRUCTURE ####
      d[j, i, ]  = betaC * C[j, i] + betaI * I[j, i] + betaG * G[j, i]      # Final demand by industry (19)
      x[j, i, ]  = Leontief %*% d[j, i, ]                                   # Gross output (20)
      Nz[j, i, ] = x[j, i, ] / pr                                           # Employment by industry (21)
      
      # E) ECOSYSTEM ####
      EN[j, i]   = sum(eps_en * x[j, i, ])                                  # Energy required for production (22)
      REN[j, i]  = sum(eps_en * eta_en * x[j, i, ])                         # Renewable energy (23)
      NEN[j, i]  = EN[j, i] - REN[j, i]                                     # Non-renewable energy (24)
      beta_e[j, i] = beta_e[j, i - 1] * (1 - g_beta_e)                      # Declining CO2 intensity (25)
      EMIS[j, i] = beta_e[j, i] * NEN[j, i]                                 # CO2 emissions (26)
      EMISz[j, i, ] = beta_e[j, i] * eps_en * (1 - eta_en) * x[j, i, ]      # CO2 emissions by industry (27)
      CO2c[j, i] = CO2c[j, i - 1] + EMIS[j, i]                              # Cumulative emissions (28)
      TEMP[j, i] = temp0 + tau * CO2c[j, i]                                   # Temperature anomaly (29)
      omega[j, i] = 1 - omega1 * (TEMP[j, i - 1] - temp0)               # Warming and target capital (30)
      
      # Matter, durable goods and socio-economic stock
      XMAT[j, i] = sum(mu_mat * x[j, i, ])                                  # Production of material goods (31)
      MAT[j, i]  = XMAT[j, i] - REC[j, i]                                   # Extraction of matter (32)
      REC[j, i]  = rho_dis * DIS[j, i]                                      # Recycled matter (33)
      DIS[j, i]  = sum(mu_mat * zeta_dc * DC[j, i - 1, ])                   # Discarded socio-economic stock (34)
      DC[j, i, ] = DC[j, i - 1, ] + xi_dc * betaC * C[j, i] - zeta_dc * DC[j, i - 1, ]  # Stock of durable goods (35)
      XDUR[j, i] = sum(mu_mat * xi_dc * betaC * C[j, i])                    # Material content of new durables (36)
      KH[j, i]   = KH[j, i - 1] + XDUR[j, i] - DIS[j, i]                    # Socio-economic stock (37)
      WA[j, i]   = MAT[j, i] - (KH[j, i] - KH[j, i - 1])                    # Waste (38)
      
      # Reserves and resources
      CONVm[j, i] = sigma_m * RES_m[j, i - 1]                               # Matter resources converted into reserves (39)
      RES_m[j, i] = RES_m[j, i - 1] - CONVm[j, i]                           # Matter resources (40)
      K_m[j, i]   = K_m[j, i - 1] + CONVm[j, i] - MAT[j, i]                 # Matter reserves (41)
      CONVe[j, i] = sigma_e * RES_e[j, i - 1]                               # Energy resources converted into reserves (42)
      RES_e[j, i] = RES_e[j, i - 1] - CONVe[j, i]                           # Energy resources (43)
      K_e[j, i]   = K_e[j, i - 1] + CONVe[j, i] - NEN[j, i]                 # Energy reserves (44)
      CEN[j, i]   = EMIS[j, i] / car                                        # Carbon mass of non-renewable energy (45)
      O2[j, i]    = EMIS[j, i] - CEN[j, i]                                  # Mass of oxygen (46)
      
      # C) BANKS ####
      L_s[j, i]  = L_s[j, i - 1] + (L_d[j, i] - L_d[j, i - 1])              # Loans supplied on demand (47)
      M_s[j, i]  = M_h[j, i]                                                # Deposits supplied on demand (48)
      B_b[j, i]  = M_s[j, i] - L_s[j, i]                                    # Bills held by banks (49)
      F_b[j, i]  = rl[j, i - 1] * L_s[j, i - 1] + rb[j, i - 1] * B_b[j, i - 1] -
        rm[j, i - 1] * M_s[j, i - 1]                                         # Bank profits (50)

      # D) GOVERNMENT AND CENTRAL BANK ####
      F_cb[j, i] = rb[j, i - 1] * B_cb[j, i - 1]                            # Central bank profits (51)
      G[j, i]    = G0[j, i] - q * (rb[j, i - 1] - rbar) * B_s[j, i - 1]     # Fiscal rule (52)
      DEF[j, i]  = G[j, i] + rb[j, i - 1] * B_s[j, i - 1] - TAX[j, i] - F_cb[j, i] # Government deficit (53)
      B_s[j, i]  = B_s[j, i - 1] + DEF[j, i]                                # Supply of bills (54)
      B_cb[j, i] = B_s[j, i] - B_h[j, i] - B_b[j, i]                        # Central bank residual (55)
      H_s[j, i]  = H_s[j, i - 1] + (B_cb[j, i] - B_cb[j, i - 1])            # Supply of cash (56)
    }
  }
}

# Display the results ####
sfcGap <- max(abs(H_h[, 2:nPeriods] - H_s[, 2:nPeriods]))     # Hidden equation: H_h = H_s
ioGap  <- max(abs(apply(x[, 2:nPeriods, ], c(1, 2), sum) -
                  apply(x[, 2:nPeriods, ], c(1, 2), function(v) sum(A %*% v)) -
                  apply(d[, 2:nPeriods, ], c(1, 2), sum)))  # IO check: x = A x + d
cat(" ******************************")
cat("\n Industries =", nIndustries)
cat("\n Max |H_h - H_s| =", sfcGap)
if (min(F_f[, 2:nPeriods]) < 0) cat("\n Warning: firms' profits are negative in some periods")
cat("\n Max IO gap =", ioGap)
cat("\n ******************************")
cat("\n Values at period", nPeriods, "(baseline | higher G): \n Y =",
    round(Y[1, nPeriods], 2), "|", round(Y[2, nPeriods], 2),
    "\n x =", round(x[1, nPeriods, ], 2), "|", round(x[2, nPeriods, ], 2),
    "\n N =", round(N[1, nPeriods], 2), "|", round(N[2, nPeriods], 2),
    "\n EMIS =", round(EMIS[1, nPeriods], 2), "|", round(EMIS[2, nPeriods], 2),
    "\n TEMP =", round(TEMP[1, nPeriods], 2), "|", round(TEMP[2, nPeriods], 2),
    "\n climate factor (omega) =", round(omega[1, nPeriods], 4), "|", round(omega[2, nPeriods], 4),
    "\n MAT =", round(MAT[1, nPeriods], 2), "|", round(MAT[2, nPeriods], 2),
    "\n WA =", round(WA[1, nPeriods], 2), "|", round(WA[2, nPeriods], 2),
    "\n KH =", round(KH[1, nPeriods], 1), "|", round(KH[2, nPeriods], 1),
    "\n F_f =", round(F_f[1, nPeriods], 2), "|", round(F_f[2, nPeriods], 2))
cat("\n ******************************")

# Plot the results ####
indCol <- c("springgreen4", "orangered", "dodgerblue3")   # Industry colours
indLab <- c("Agriculture", "Manufacturing", "Services")   # Industry names
per    <- 2:nPeriods                                       # Periods shown

op = par(mfrow = c(3, 2), mar = c(4, 4, 3, 1))

# a) Consistency check (both scenarios): H_h - H_s should hug zero
plot(H_h[1, per] - H_s[1, per], type = "l", col = "seagreen", lwd = 2,
     font.main = 1, main = "a) Consistency check: H_h - H_s", xlab = "period", ylab = "",
     ylim = range(-1, 1))
lines(H_h[2, per] - H_s[2, per], col = "orange", lwd = 2, lty = 2)
abline(h = 0, lty = 3)
legend("topright", c("Baseline", "Higher G"), col = c("seagreen", "orange"),
       lwd = 2, lty = c(1, 2), bty = "n")

# b) GDP: baseline vs higher government spending
plot(Y[2, per], type = "l", col = "coral3", lwd = 2, font.main = 1,
     main = "b) GDP", xlab = "period", ylab = "", ylim = range(Y[, per]))
lines(Y[1, per], col = "black", lwd = 2, lty = 2)
legend("bottomright", c("Higher G", "Baseline"), col = c("coral3", "black"),
       lwd = 2, lty = c(1, 2), bty = "n")

# c) Material flows (higher G)
plot(MAT[2, per], type = "l", col = "sienna", lwd = 2, font.main = 1,
     main = "c) Material flows (higher G)", xlab = "period", ylab = "Gt",
     ylim = range(0, MAT[2, per], WA[2, per]))
lines(WA[2, per], col = "gray40", lwd = 2, lty = 2)
lines(REC[2, per], col = "forestgreen", lwd = 2, lty = 3)
legend("right", c("Extracted matter", "Waste", "Recycled matter"),
       col = c("sienna", "gray40", "forestgreen"), lwd = 2, lty = 1:3, bty = "n")

# d) CO2 emissions by industry (higher G)
matplot(EMISz[2, per, ], type = "l", lty = 1, lwd = 2, col = indCol, font.main = 1,
        main = "d) CO2 emissions by industry (higher G)", xlab = "period", ylab = "Gt")
legend("topright", indLab, col = indCol, lwd = 2, bty = "n")

# e) Temperature anomaly
plot(TEMP[2, per], type = "l", col = "coral3", lwd = 2, font.main = 1,
     main = "e) Atmospheric temperature anomaly", xlab = "period", ylab = "C",
     ylim = range(TEMP[, per]))
lines(TEMP[1, per], col = "black", lwd = 2, lty = 2)
legend("bottomright", c("Higher G", "Baseline"), col = c("coral3", "black"),
       lwd = 2, lty = c(1, 2), bty = "n")

# f) Depletion rates of reserves
dm = 100 * MAT[, 3:nPeriods] / K_m[, 2:(nPeriods - 1)]
de = 100 * NEN[, 3:nPeriods] / K_e[, 2:(nPeriods - 1)]
plot(dm[2, ], type = "l", col = "sienna", lwd = 2, font.main = 1,
     main = "f) Depletion rates of reserves", xlab = "period (from 3)", ylab = "%",
     ylim = range(dm, de))
lines(dm[1, ], col = "sienna", lwd = 1, lty = 2)
lines(de[2, ], col = "gray30", lwd = 2)
lines(de[1, ], col = "gray30", lwd = 1, lty = 2)
legend("topleft", c("Matter (higher G)", "Energy (higher G)", "Baseline"),
       col = c("sienna", "gray30", "black"), lwd = c(2, 2, 1), lty = c(1, 1, 2), bty = "n")

par(op)
