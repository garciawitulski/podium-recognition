# figures.R - draws the figures of the article from the estimates that the Stata steps leave in output/
# Usage, from the folder of the repository: Rscript R/figures.R
# Writes each figure to figures/ as PDF and PNG.
library(ggplot2)
library(patchwork)

red <- "#B2182B"
dark <- "grey20"
light <- "grey55"
theme_set(theme_classic(base_size = 8) + theme(
  axis.line = element_line(linewidth = 0.3), axis.ticks = element_line(linewidth = 0.3), axis.text = element_text(size = 7, colour = "black"),
  axis.title = element_text(size = 8), plot.title = element_text(size = 8, hjust = 0), plot.tag = element_text(size = 9, face = "bold"),
  legend.title = element_blank(), legend.text = element_text(size = 7), legend.background = element_blank(),
  legend.key.size = unit(8, "pt")))
dir.create("figures", showWarnings = FALSE)
read <- function(name) read.csv(file.path("output", paste0(name, ".csv")), check.names = FALSE)
save_figure <- function(plot, name, width, height) {
  ggsave(file.path("figures", paste0(name, ".pdf")), plot, width = width, height = height, device = cairo_pdf)
  ggsave(file.path("figures", paste0(name, ".png")), plot, width = width, height = height, dpi = 400)
}
estimate_label <- function(b, se) sprintf("%.2f pp (SE %.2f)", b, se)
minus <- function(x) sub("-", "\u2212", format(x, trim = TRUE))
steps <- function(by) function(limits) seq(ceiling(limits[1] / by) * by, limits[2], by)

# ---- Figures 1 and 2: competing again on each side of the cutoff
points <- read("fig1_fig2_points")
boundaries <- read("table3_validity")
boundaries <- boundaries[boundaries$panel == "boundary", ]
cutoff_plot <- function(k, colour, dots, size) {
  d <- points[points$k == k, ]
  ggplot(mapping = aes(x, y)) +
    geom_vline(xintercept = 0, linewidth = 0.3, linetype = "33", colour = light) +
    geom_ribbon(aes(ymin = low, ymax = high, group = upper), d[d$part == "line", ], fill = colour, alpha = 0.15) +
    geom_line(aes(group = upper), d[d$part == "line", ], colour = colour, linewidth = 0.5) +
    geom_point(data = d[d$part == "bin", ], colour = dots, size = size) +
    scale_x_continuous(limits = c(-3.15, 3.15), breaks = -3:3, labels = minus, expand = c(0, 0))
}
main <- boundaries[2, ]
fig1 <- cutoff_plot(3, red, dark, 0.9) + scale_y_continuous(breaks = steps(1)) +
  annotate("text", x = -3.05, y = Inf, label = "4th place", hjust = 0, vjust = 1.4, size = 7 / .pt, colour = "grey35") +
  annotate("text", x = 3.05, y = Inf, label = "3rd place", hjust = 1, vjust = 1.4, size = 7 / .pt, colour = "grey35") +
  labs(x = "Margin (% of the 4th-place total)", y = "Competes again within 12 months (%)",
       title = paste("Jump at the podium:", estimate_label(main$estimate, main$se))) +
  theme(plot.title = element_text(colour = red))
save_figure(fig1, "fig1_podium_cutoff", 3.7, 2.8)

titles <- c("2nd vs 3rd (both on the podium)", "3rd vs 4th (podium boundary)", "4th vs 5th (both off the podium)")
bins <- points[points$part == "bin", ]
span <- max(tapply(bins$y, bins$k, function(y) diff(range(y)))) + 2
panels <- lapply(2:4, function(k) {
  at_podium <- k == 3
  centre <- mean(range(bins$y[bins$k == k]))
  cutoff_plot(k, if (at_podium) red else light, if (at_podium) dark else "grey40", 0.7) +
    scale_y_continuous(breaks = steps(2)) + coord_cartesian(ylim = centre + c(-0.5, 0.5) * span) +
    labs(x = if (at_podium) "Margin over the boundary (% of the lower-placed total)" else NULL,
         y = if (k == 2) "Competes again within 12 months (%)" else NULL,
         title = paste0(titles[k - 1], "\nJump: ", estimate_label(boundaries$estimate[k - 1], boundaries$se[k - 1]))) +
    theme(plot.title = element_text(colour = if (at_podium) red else "grey15"))
})
save_figure(wrap_plots(panels, nrow = 1), "fig2_other_cutoffs", 7.4, 2.7)

# ---- Figure 3: bandwidths
bandwidths <- read("fig3_bandwidth")
bandwidths$main <- bandwidths$h == 2
fig3 <- ggplot(bandwidths, aes(h, estimate, colour = main)) +
  geom_hline(yintercept = 0, linewidth = 0.3, colour = light) +
  geom_linerange(aes(ymin = estimate - 1.96 * se, ymax = estimate + 1.96 * se), linewidth = 0.4) +
  geom_point(aes(fill = main), shape = 21, size = 1.4, stroke = 0.4) +
  scale_colour_manual(values = c(`FALSE` = dark, `TRUE` = red), guide = "none") +
  scale_fill_manual(values = c(`FALSE` = "white", `TRUE` = red), guide = "none") +
  scale_x_continuous(breaks = steps(0.5)) + scale_y_continuous(breaks = steps(1), labels = minus) +
  labs(x = "Bandwidth (% of the 4th-place total)", y = "Effect of the podium (pp)")
save_figure(fig3, "fig3_bandwidth", 3.7, 2.6)

# ---- Figure 4: months after the contest
months <- read("fig4_dynamics")
fig4 <- ggplot(months, aes(month, estimate)) +
  geom_ribbon(aes(ymin = estimate - 1.96 * se, ymax = estimate + 1.96 * se), fill = red, alpha = 0.15) +
  geom_hline(yintercept = 0, linewidth = 0.3, colour = light) +
  geom_vline(xintercept = 12, linewidth = 0.3, linetype = "12", colour = light) +
  geom_line(colour = red, linewidth = 0.6) + geom_point(colour = red, size = 0.9) +
  scale_x_continuous(breaks = c(1, 6, 12, 18, 24, 30, 36), expand = expansion(add = 0.6)) +
  scale_y_continuous(breaks = steps(0.5), labels = minus) +
  labs(x = "Months after the contest", y = "Effect of the podium on having\ncompeted again (pp)")
save_figure(fig4, "fig4_dynamics", 5.2, 3)

# ---- Figure 5: jump at each boundary between places, and gap between the two lifters by margin
jumps <- read("table11_boundaries")
jumps <- jumps[jumps$sample == "all", ]
jumps$places <- factor(jumps$k, labels = paste0(1:6, "\u2013", 2:7))
jumps$type <- factor(ifelse(jumps$changes == "rank only", "Only the rank changes", "Recognition changes"),
                     levels = c("Recognition changes", "Only the rank changes"))
panel_a <- ggplot(jumps, aes(places, estimate)) +
  geom_hline(yintercept = 0, linewidth = 0.3, linetype = "12", colour = light) +
  geom_linerange(aes(ymin = estimate - 1.96 * se, ymax = estimate + 1.96 * se), linewidth = 0.45, colour = ifelse(jumps$k == 3, red, dark)) +
  geom_point(aes(shape = type), size = 1.9, stroke = 0.5, colour = ifelse(jumps$k == 3, red, dark), fill = "white") +
  scale_shape_manual(values = c(19, 21)) + scale_y_continuous(breaks = steps(1), labels = minus) +
  coord_cartesian(ylim = c(-2.2, 4.4)) +
  labs(x = "Places on each side of the boundary", y = "Jump in competing again (pp)", title = "The jump is largest at the medal line", tag = "a") +
  theme(legend.position = "inside", legend.position.inside = c(0.02, 1.02), legend.justification = c(0, 1))
gaps <- read("fig5_gap_by_margin")
tied <- gaps[gaps$part == "tied", ]
panel_b <- ggplot(mapping = aes(x, y)) +
  geom_hline(yintercept = 0, linewidth = 0.3, linetype = "12", colour = light) +
  geom_ribbon(aes(ymin = low, ymax = high), gaps[gaps$part == "line", ], fill = red, alpha = 0.15) +
  geom_line(data = gaps[gaps$part == "line", ], colour = red, linewidth = 0.5) +
  geom_point(data = gaps[gaps$part == "bin", ], colour = dark, size = 1.3) +
  geom_linerange(aes(ymin = low, ymax = high), tied, colour = dark, linewidth = 0.45) +
  geom_point(data = tied, shape = 22, colour = dark, fill = "white", size = 1.9, stroke = 0.5) +
  annotate("segment", x = 0.12, xend = 1.25, y = tied$y + 0.15, yend = 3.75, linewidth = 0.25, colour = light) +
  annotate("text", x = 0.55, y = 3.85, label = "Tied totals", hjust = 0, vjust = 0, size = 7 / .pt, colour = dark) +
  scale_x_continuous(limits = c(-0.6, 10.4), breaks = seq(0, 10, 2), expand = c(0, 0)) +
  scale_y_continuous(breaks = 0:7) +
  labs(x = "Margin (% of the 4th-place total)", y = "3rd minus 4th place,\ncompeting again (pp)",
       title = "The gap starts above zero and rises with the margin", tag = "b")
save_figure(panel_a + panel_b + plot_layout(widths = c(1, 1.15)), "fig5_boundaries_and_value", 6.9, 2.8)

# ---- Figure A1: margins between adjacent places
margins <- read("figA1_margins")
margins$label <- factor(margins$interval, labels = sub("-", "\u2013", unique(margins$label[order(margins$interval)])))
margins$boundary <- factor(margins$k, labels = c("2nd/3rd", "3rd/4th", "4th/5th"))
figA1 <- ggplot(margins, aes(label, share, fill = boundary)) +
  geom_col(position = position_dodge(width = 0.81), width = 0.81) +
  scale_fill_manual(values = c("grey75", red, "grey40")) +
  scale_y_continuous(breaks = steps(2), expand = expansion(mult = c(0, 0.05))) +
  labs(x = "Margin between adjacent places (kg)", y = "Contests (%)") +
  theme(axis.text.x = element_text(angle = 35, hjust = 1), legend.position = "inside", legend.position.inside = c(1, 1),
        legend.justification = c(1, 1))
save_figure(figA1, "figA1_margins", 3.7, 2.7)
