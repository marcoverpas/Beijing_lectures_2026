# *************************************************************************
#  Model IO-SBM, fixed prices (3 industries)
#  Model SBM (closed economy) with a 3-industry input-output core and all prices equal to 1
#  Sources: Godley & Lavoie, Monetary Economics, chapters 4 and 7;
#           IO core as in the Leeds lectures (IO-PC, IO-BMW)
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
kappaj      <- c(0.8, 1.3, 0.3)       # Target capital-gross output ratios by industry (agriculture, manufacturing, services)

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
KT    <- matrix(0, nScenarios, nPeriods)  # Target capital stock
DA    <- matrix(0, nScenarios, nPeriods)  # Depreciation allowances
AF    <- matrix(0, nScenarios, nPeriods)  # Amortisation funds
L_d   <- matrix(0, nScenarios, nPeriods)  # Demand for bank loans

# Industry-level variables as arrays [scenario, period, industry] ####
d     <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Final demand by industry
x     <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Gross output
Nz    <- array(0, dim = c(nScenarios, nPeriods, nIndustries))  # Employment by industry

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
      KT[j, i]   = sum(kappaj * x[j, i - 1, ])                          # Target capital (13)
      DA[j, i]   = delta * K[j, i - 1]                                      # Depreciation allowances (14)
      AF[j, i]   = DA[j, i]                                                 # Amortisation funds (15)
      I[j, i]    = gamma * (KT[j, i] - K[j, i - 1]) + DA[j, i]              # Gross investment (16)
      K[j, i]    = K[j, i - 1] + I[j, i] - DA[j, i]                         # Capital accumulation (17)
      L_d[j, i]  = L_d[j, i - 1] + I[j, i] - AF[j, i]                       # Loans fund net investment   (18)

      # INDUSTRIAL STRUCTURE ####
      d[j, i, ]  = betaC * C[j, i] + betaI * I[j, i] + betaG * G[j, i]      # Final demand by industry (19)
      x[j, i, ]  = Leontief %*% d[j, i, ]                                   # Gross output (20)
      Nz[j, i, ] = x[j, i, ] / pr                                           # Employment by industry (21)
      
      # C) BANKS ####
      L_s[j, i]  = L_s[j, i - 1] + (L_d[j, i] - L_d[j, i - 1])              # Loans supplied on demand (22)
      M_s[j, i]  = M_h[j, i]                                                # Deposits supplied on demand (23)
      B_b[j, i]  = M_s[j, i] - L_s[j, i]                                    # Bills held by banks (24)
      F_b[j, i]  = rl[j, i - 1] * L_s[j, i - 1] + rb[j, i - 1] * B_b[j, i - 1] -
        rm[j, i - 1] * M_s[j, i - 1]                                         # Bank profits (25)

      # D) GOVERNMENT AND CENTRAL BANK ####
      F_cb[j, i] = rb[j, i - 1] * B_cb[j, i - 1]                            # Central bank profits (26)
      G[j, i]    = G0[j, i] - q * (rb[j, i - 1] - rbar) * B_s[j, i - 1]     # Fiscal rule (27)
      DEF[j, i]  = G[j, i] + rb[j, i - 1] * B_s[j, i - 1] - TAX[j, i] - F_cb[j, i] # Government deficit (28)
      B_s[j, i]  = B_s[j, i - 1] + DEF[j, i]                                # Supply of bills (29)
      B_cb[j, i] = B_s[j, i] - B_h[j, i] - B_b[j, i]                        # Central bank residual (30)
      H_s[j, i]  = H_s[j, i - 1] + (B_cb[j, i] - B_cb[j, i - 1])            # Supply of cash (31)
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

# c) Final demand by industry (higher G)
matplot(d[2, per, ], type = "l", lty = 1, lwd = 2, col = indCol, font.main = 1,
        main = "c) Final demand by industry (higher G)", xlab = "period", ylab = "")
legend("right", indLab, col = indCol, lwd = 2, bty = "n")

# d) Gross output by industry (higher G)
matplot(x[2, per, ], type = "l", lty = 1, lwd = 2, col = indCol, font.main = 1,
        main = "d) Gross output by industry (higher G)", xlab = "period", ylab = "")
legend("right", indLab, col = indCol, lwd = 2, bty = "n")

# e) Employment by industry (higher G)
matplot(Nz[2, per, ], type = "l", lty = 1, lwd = 2, col = indCol, font.main = 1,
        main = "e) Employment by industry (higher G)", xlab = "period", ylab = "")
legend("right", indLab, col = indCol, lwd = 2, bty = "n")

# f) Change in gross output by industry (higher G vs baseline, last period)
barplot(100 * (x[2, nPeriods, ] / x[1, nPeriods, ] - 1), names.arg = indLab, col = indCol,
        font.main = 1, main = "f) Gross output: higher G vs baseline (%)", ylab = "%")
abline(h = 0)

par(op)
