function fcn_plot_jacobian(fig, jac)
%FCN_PLOT_JACOBIAN redraws the live window of the Jacobian search (2 x 2
%tiles laid out as the Jacobian matrix, updated after each Jacobian point)
%   Upper left:  P vs Mp      (dP/dMp)       Upper right: P vs phi_m (dP/dphi_m)
%   Lower left:  Q vs Mp      (dQ/dMp)       Lower right: Q vs phi_m (dQ/dphi_m)
%   Green point: aligned point (Mp0, phi_m0, P0, Q0). Blue points: Mp steps,
%   red points: phi_m steps. Line: linear fit (polyfit, same as the
%   supervisor script), its slope is the Jacobian term shown in the title.
%
%   jac: Mp0, phi_m0, P0, Q0 (aligned point), M, P_M, Q_M (Mp steps),
%        phim, P_phim, Q_phim (phi_m steps), J (2x2 Jacobian, [] until
%        computed), label (text of the window title)

figure(fig);
clf(fig);
main = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
if isempty(jac.J)
    title(main, jac.label, 'FontWeight', 'bold');
else
    title(main, {jac.label, sprintf('J = [%.2f  %.2f ; %.2f  %.2f]', jac.J(1,1), jac.J(1,2), jac.J(2,1), jac.J(2,2))}, 'FontWeight', 'bold');
end

blue = [0 0.447 0.741];
red = [0.85 0.1 0.1];

plotDerivative(nexttile(main, 1), jac.Mp0, jac.P0, jac.M, jac.P_M, blue, 'M_p', 'P [W]', '\partialP/\partialM_p', 'W');
plotDerivative(nexttile(main, 2), jac.phi_m0, jac.P0, jac.phim, jac.P_phim, red, '\phi_m [rad]', 'P [W]', '\partialP/\partial\phi_m', 'W/rad');
plotDerivative(nexttile(main, 3), jac.Mp0, jac.Q0, jac.M, jac.Q_M, blue, 'M_p', 'Q [VAr]', '\partialQ/\partialM_p', 'VAr');
plotDerivative(nexttile(main, 4), jac.phi_m0, jac.Q0, jac.phim, jac.Q_phim, red, '\phi_m [rad]', 'Q [VAr]', '\partialQ/\partial\phi_m', 'VAr/rad');

drawnow;

end

function plotDerivative(ax, x0, y0, x, y, color, xName, yName, dName, unit)
% One Jacobian term: aligned point, measured points and their linear fit
hold(ax, 'on'), grid(ax, 'on'), box(ax, 'on')
plot(ax, x0, y0, 'o', 'Color', [0 0.6 0], 'MarkerFaceColor', [0 0.6 0], 'MarkerSize', 7); %aligned point
plot(ax, [NaN, x], [NaN, y], '.', 'Color', color, 'MarkerSize', 18); %NaN: line exists even without points
slopeText = 'not enough points';
if numel(x) >= 2
    c = polyfit(x, y, 1); %same fit as the supervisor script: c(1) is the Jacobian term
    xFit = [min([x0, x]), max([x0, x])];
    plot(ax, xFit, polyval(c, xFit), '-', 'Color', 0.5 * color + 0.5, 'LineWidth', 1.5); %lighter line
    slopeText = sprintf('%.2f %s', c(1), unit);
end
xlabel(ax, xName), ylabel(ax, yName)
title(ax, sprintf('%s = %s', dName, slopeText))
end
