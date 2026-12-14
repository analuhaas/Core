%% Figures of the PQ search of 2026-12-03/04 (main_supervisor_script_HAAS_20261125.m)
% Fig. 1: PQ diagram (grey/red/black points as in the live panel) with the
%         angle lines theta_list the search should have followed (black dashed)
% Fig. 2: ScopeMimicry v_c regulation, low power point of the 0 deg line (2 grid periods)
% Fig. 3: ScopeMimicry v_c regulation, black point of the 0 deg line (2 grid periods)
% Fig. 4: PicoScope v_c, low power point of the 0 deg line (2 grid periods)
% Fig. 5: PicoScope v_c, black point of the 0 deg line (2 grid periods)
% Fig. 6: PicoScope i_c_pos at the black point of the 0 deg line: time (2 grid periods) and harmonics
% Fig. 7: PicoScope v_c at the black point of the 0 deg line: time (2 grid periods) and harmonics
% Fig. 8: power calculation methods compared at the black (constraint) points
% Fig. 9: zoom on the high-frequency ripple of v_c
% Fig. 10: PQ diagram of the 3rd harmonic (FFT method), points coloured as in figure 1
% Fig. 11: PQ diagram of the 5th harmonic (FFT method), points coloured as in figure 1
% Fig. 12: PQ diagrams of 50, 150 and 250 Hz with the points out of the current
%          harmonic limits (THD_i <= 5 %, I_3 and I_5 < 4 % of the 4 A rms max current)

clear, close all

folder = fileparts(mfilename('fullpath'));

% Same settings as in the supervisor script used for the PQ search
f0 = 50;            % [Hz] grid frequency
theta_list = 0:30:330; % [deg] angle lines of the PQ search
If_lim = 4;         % [A rms] fuse current limit (rms of i_c_pos)
Il_lim = 13;        % [A rms] inductance current limit (rms of i_c_pos)
numPeriodsPlot = 2; % grid periods shown in the time plots
hMax = 25;          % highest harmonic order shown in the FFT plots
harmOrders = [3 5]; % harmonic orders of the harmonic PQ diagrams (figures 10 and 11)
hTHD = 40;          % highest harmonic order in the THD_i calculation
Iref = If_lim;      % [A rms] reference current of the harmonic percentages (max current)
THDi_lim = 5;       % [%] limit THD_i <= 5 %
Ih_lim = 4;         % [%] limits I_3 < 4 % and I_5 < 4 % of Iref

% Points of figures 2 to 7 (0 deg line, recorded on 2026-12-04)
fileLowPower  = 'PQpoint_20261204_142227_Mp0.4503_phim-0.0045_PQ search.mat'; % first point of the 0 deg line
fileHighPower = 'PQpoint_20261204_143310_Mp0.5417_phim-0.0115_PQ search.mat'; % black point of the 0 deg line

%% Load the PQ search points (stage "PQ search" only, as in the live panel)

files = dir(fullfile(folder, '*PQ search.mat'));
[~, order] = sort({files.name}); % file names start with date and time: chronological order
files = files(order);
numPoints = numel(files);

vars = {'Pfft', 'Qfft', 'Psogi', 'Qsogi', 'Pab', 'Qab', 'Peq', 'Qeq', 'Icpos_rms', 'sm_P_board', 'sm_Q_board', 'Mp', 'phi_m'};
pts = struct('name', {files.name});
for k = 1:numPoints
    s = load(fullfile(folder, files(k).name), vars{:});
    for v = 1:numel(vars)
        pts(k).(vars{v}) = s.(vars{v});
    end
    pts(k).P_board = mean(s.sm_P_board);
    pts(k).Q_board = mean(s.sm_Q_board);

    % Harmonic active and reactive powers (FFT method, from v_c and i_c_pos of PicoScope 1)
    w = load(fullfile(folder, files(k).name), 't_scope1', 'v_c', 'i_c_pos');
    [pts(k).P_h, pts(k).Q_h] = harmonicPQ(w.t_scope1, w.v_c, w.i_c_pos, f0, harmOrders);

    % Current harmonics: THD_i (w.r.t. the fundamental) and I_3, I_5 in % of Iref
    Ih = currentHarmonics(w.t_scope1, w.i_c_pos, f0, hTHD); % [A rms] orders 1..hTHD
    pts(k).THDi = 100*sqrt(sum(Ih(2:end).^2))/Iref;
    pts(k).I3_pct = 100*Ih(3)/Iref;
    pts(k).I5_pct = 100*Ih(5)/Iref;
end

P = [pts.Pfft];
Q = [pts.Qfft];
Irms = [pts.Icpos_rms];

% Point class, same rule as in the PQ search (step 5):
% 2 = black (a constraint is reached), 1 = red (80 % to 100 % of a constraint), 0 = grey
constraints = [(Irms - If_lim)/If_lim; (Irms - Il_lim)/Il_lim];
cls = zeros(1, numPoints);
cls(any(constraints >= -0.2, 1)) = 1;
cls(any(constraints >= 0, 1)) = 2;

% Angle line of each point: a line ends at its black point, and its angle is
% the multiple of 30 deg closest to the direction of its first point
lineId = cumsum([1, cls(1:end-1) == 2]);
numLines = max(lineId);
lineTheta = zeros(1, numLines);
for n = 1:numLines
    first = find(lineId == n, 1);
    lineTheta(n) = mod(round(atan2d(Q(first), P(first))/30)*30, 360);
end
pointTheta = lineTheta(lineId);

% Aligned point (switch closed checkpoint) of the 2026-12-03 run
fileAligned = dir(fullfile(folder, '*after_switchclosed.mat'));
aligned = load(fullfile(folder, fileAligned(1).name), 'Pfft', 'Qfft');

%% Figure 1: PQ diagram with the theoretical angle lines

Vs_exp = 12*sqrt(2);
Udc_exp = 40;
f_exp = 50;
Rf = 2*20e-3;%comes from kicad
Lf = 2*33e-6; %comes from kicad
phim_exp = [pts.phi_m]; % [rad] phase applied at each PQ search point (same order as P, Q)
M_exp = [pts.Mp];        % modulation index applied at each PQ search point

% Theoretical lines: for each search line, a fine path in (M, phi_m) through
% the experimental points of the line, starting one step back from its first
% point (= the aligned point the line starts from) along the first step
numFine = 200; % theoretical points per search line
phim_list = [];
M_list = [];
for n = 1:numLines
    idx = find(lineId == n);
    Mn = M_exp(idx);
    phin = phim_exp(idx);
    if numel(idx) >= 2 % start of the line: one step back along the first step
        Mn = [2*Mn(1) - Mn(2), Mn];
        phin = [2*phin(1) - phin(2), phin];
    end
    % arc length along the path in (M, phi_m), repeated points removed
    s = [0, cumsum(hypot(diff(Mn), diff(phin)))];
    [s, iu] = unique(s);
    if numel(s) < 2
        continue
    end
    sFine = linspace(0, s(end), numFine);
    M_list = [M_list, interp1(s, Mn(iu), sFine)];       %#ok<AGROW>
    phim_list = [phim_list, interp1(s, phin(iu), sFine)]; %#ok<AGROW>
end
PQ_lim = ceil(max(hypot(P, Q))/10)*10 + 5;

figure(1), clf, hold on, grid on, box on, axis square
% for theta = theta_list
%     hLine = plot([0, PQ_lim*sqrt(2)*cosd(theta)], [0, PQ_lim*sqrt(2)*sind(theta)], '--k', 'LineWidth', 0.8);
% end
hPQ(2) = plot(P(cls == 0), Q(cls == 0), '.', 'Color', [0.6 0.6 0.6], 'MarkerSize', 14);
hPQ(3) = plot(P(cls == 1), Q(cls == 1), '.r', 'MarkerSize', 14);
hPQ(4) = plot(P(cls == 2), Q(cls == 2), 'xk', 'MarkerSize', 10, 'LineWidth', 1.5);
hPQ(1) = plot(aligned.Pfft, aligned.Qfft, 'ob', 'MarkerSize', 9, 'LineWidth', 1.5); % drawn last: on top of the grey points
fcn_plot_mphilines(Vs_exp,Udc_exp,f_exp,Rf,Lf,phim_list,M_list)
% xlim([-PQ_lim PQ_lim]), ylim([-PQ_lim PQ_lim])
xlabel('P (W)'), ylabel('Q (VAr)')
% legend([hPQ, hLine], {'aligned point', 'grey point', 'red point', 'black point (constraint)', 'angle line \theta'}, ...
%     'Location', 'eastoutside')
legend(hPQ, {'aligned point', 'grey point', 'red point', 'black point (constraint)'}, ...
    'Location', 'eastoutside')

%% Figures 2 and 3: ScopeMimicry v_c regulation (2 grid periods)

plotScopeMimicryRegulation(2, fullfile(folder, fileLowPower), f0, numPeriodsPlot);
plotScopeMimicryRegulation(3, fullfile(folder, fileHighPower), f0, numPeriodsPlot);

%% Figures 4 and 5: PicoScope v_c (2 grid periods)

plotPicoscopeVc(4, fullfile(folder, fileLowPower), f0, numPeriodsPlot);
plotPicoscopeVc(5, fullfile(folder, fileHighPower), f0, numPeriodsPlot);

%% Figures 6 and 7: i_c_pos and v_c at the black point of the 0 deg line, time and harmonics

high = load(fullfile(folder, fileHighPower), 't_scope1', 'i_c_pos', 'v_c');
plotTimeAndHarmonics(6, high.t_scope1, high.i_c_pos, high.v_c, f0, numPeriodsPlot, hMax, 'i_{c,pos}', 'A');
plotTimeAndHarmonics(7, high.t_scope1, high.v_c, high.v_c, f0, numPeriodsPlot, hMax, 'v_c', 'V');

%% Figure 8: power calculation methods at the black (constraint) points

% PQ diagram as in figure 1, with the black points given by each power calculation method
black = find(cls == 2);

methodsP = {'Pfft', 'Psogi', 'Pab', 'Peq', 'P_board'};
methodsQ = {'Qfft', 'Qsogi', 'Qab', 'Qeq', 'Q_board'};
methodNames = {'FFT (fundamental)', 'SOGI', 'Hilbert (\alpha\beta)', 'traditional (|Q| only)', 'board (ScopeMimicry)'};
markers = {'x', 's', 'd', '^', 'o'};
colors = [0 0 0; lines(4)]; % FFT in black, as the black points of figure 1

Pm = zeros(numel(methodsP), numel(black));
Qm = zeros(numel(methodsP), numel(black));
for m = 1:numel(methodsP)
    Pm(m, :) = [pts(black).(methodsP{m})];
    Qm(m, :) = [pts(black).(methodsQ{m})];
end
Qm(4, :) = sign(Qm(1, :)).*Qm(4, :); % Qeq = sqrt(S^2 - P^2) has no sign: sign taken from the FFT method
PQ_lim8 = ceil(max(hypot(Pm(:), Qm(:)))/10)*10 + 5;

figure(8), clf, hold on, grid on, box on, axis square
% for theta = theta_list
%     hLine = plot([0, PQ_lim8*sqrt(2)*cosd(theta)], [0, PQ_lim8*sqrt(2)*sind(theta)], '--k', 'LineWidth', 0.8);
% end
hM = gobjects(1, numel(methodsP));
for m = numel(methodsP):-1:1 % FFT drawn last: on top
    hM(m) = plot(Pm(m, :), Qm(m, :), markers{m}, 'Color', colors(m, :), 'MarkerSize', 9, 'LineWidth', 1.5);
end
xlim([-PQ_lim8 PQ_lim8]), ylim([-PQ_lim8 PQ_lim8])
xlabel('P (W)'), ylabel('Q (VAr)')
legend(hM, methodNames, 'Location', 'eastoutside')

%% Figure 9: zoom on 5 periods of the high-frequency ripple of v_c (black point of the 0 deg line)

numRipplePeriods = 5;
fCut = 2e3;                     % [Hz] the grid harmonics are below, the ripple above
t = high.t_scope1(:); v = high.v_c(:);
Ts = t(2) - t(1);

% ripple = v_c without its content below fCut (ideal filter on the FFT)
N = numel(v);
fAxis = (0:N-1).'/(N*Ts);
Vf = fft(v);
Vf(fAxis < fCut | fAxis > 1/Ts - fCut) = 0;
ripple = real(ifft(Vf));

% frequency: peak of the ripple spectrum, on 4 ms around the largest burst
% (Hann window, zero padding for a fine frequency step)
[~, iMax] = max(movmean(ripple.^2, round(0.5e-3/Ts)));
nWin = round(4e-3/Ts);
iw = min(max(1, iMax - floor(nWin/2)), N - nWin + 1) + (0:nWin-1);
nPad = 2^nextpow2(64*nWin);
R = abs(fft(ripple(iw) .* hann(nWin), nPad));
fPad = (0:nPad/2-1).'/(nPad*Ts);
[~, iPk] = max(R(1:nPad/2) .* (fPad > fCut));
fRipple = fPad(iPk);
fprintf('v_c ripple: %.2f kHz (period %.1f us), %.2f V peak, around t = %.2f ms of the capture\n', ...
    fRipple/1e3, 1e6/fRipple, max(abs(ripple(iw))), 1e3*(t(iMax) - t(1)));

% 5 ripple periods centred on the largest burst
nShow = round(numRipplePeriods/(fRipple*Ts));
iz = iMax - floor(nShow/2) + (0:nShow);
figure(9), clf, hold on, grid on, box on
plot(1e3*(t(iz) - t(iz(1))), v(iz), '.-', 'LineWidth', 1.2, 'MarkerSize', 10);
xlim([0 1e3*(t(iz(end)) - t(iz(1)))])
xlabel('Time (ms)'), ylabel('v_c (V)')

%% Figures 10 and 11: PQ diagrams of the 3rd and 5th harmonics (FFT method)

P_h = reshape([pts.P_h], numel(harmOrders), numPoints); % row n: harmonic harmOrders(n)
Q_h = reshape([pts.Q_h], numel(harmOrders), numPoints);

for n = 1:numel(harmOrders)
    h = harmOrders(n);
    figure(9 + n), clf, hold on, grid on, box on, axis square
    hH = gobjects(1, 3);
    hH(1) = plot(P_h(n, cls == 0), Q_h(n, cls == 0), '.', 'Color', [0.6 0.6 0.6], 'MarkerSize', 14);
    hH(2) = plot(P_h(n, cls == 1), Q_h(n, cls == 1), '.r', 'MarkerSize', 14);
    hH(3) = plot(P_h(n, cls == 2), Q_h(n, cls == 2), 'xk', 'MarkerSize', 10, 'LineWidth', 1.5);
    lim = max(abs([P_h(n, :), Q_h(n, :)]))*1.1;
    xlim([-lim lim]), ylim([-lim lim])
    xline(0, ':k'), yline(0, ':k')
    xlabel(sprintf('P_%d (W)', h)), ylabel(sprintf('Q_%d (VAr)', h))
    title(sprintf('Harmonic %d (%g Hz), FFT method', h, h*f0))
    legend(hH, {'grey point', 'red point', 'black point (constraint)'}, 'Location', 'eastoutside')
end

%% Figure 12: points out of the current harmonic limits, on the PQ diagrams of 50, 150 and 250 Hz

THDi = [pts.THDi];
I3_pct = [pts.I3_pct];
I5_pct = [pts.I5_pct];
outTHD = THDi > THDi_lim;
outI3 = I3_pct >= Ih_lim;
outI5 = I5_pct >= Ih_lim;
inLim = ~(outTHD | outI3 | outI5);

fprintf('Current harmonic limits (%d points): %d within all limits, %d with THD_i > %g %%, %d with I_3 >= %g %%, %d with I_5 >= %g %% (of %g A)\n', ...
    numPoints, nnz(inLim), nnz(outTHD), THDi_lim, nnz(outI3), Ih_lim, nnz(outI5), Ih_lim, Iref);

Pd = {P, P_h(harmOrders == 3, :), P_h(harmOrders == 5, :)};
Qd = {Q, Q_h(harmOrders == 3, :), Q_h(harmOrders == 5, :)};
fd = [1 3 5]*f0;

figure(12), clf
tl = tiledlayout(1, 3, 'TileSpacing', 'compact');
for n = 1:3
    nexttile(tl); hold on, grid on, box on, axis square
    hL = gobjects(1, 4);
    % NaN appended: plot returns one handle even when a category is empty (legend stays complete)
    hL(1) = plot([Pd{n}(inLim), NaN], [Qd{n}(inLim), NaN], '.', 'Color', [0.6 0.6 0.6], 'MarkerSize', 14);
    hL(2) = plot([Pd{n}(outTHD), NaN], [Qd{n}(outTHD), NaN], 'or', 'MarkerSize', 8, 'LineWidth', 1.2);
    hL(3) = plot([Pd{n}(outI3), NaN], [Qd{n}(outI3), NaN], '+b', 'MarkerSize', 8, 'LineWidth', 1.2);
    hL(4) = plot([Pd{n}(outI5), NaN], [Qd{n}(outI5), NaN], 'xm', 'MarkerSize', 8, 'LineWidth', 1.2);
    lim = max(abs([Pd{n}, Qd{n}]))*1.1;
    xlim([-lim lim]), ylim([-lim lim])
    xline(0, ':k'), yline(0, ':k')
    xlabel('P (W)'), ylabel('Q (VAr)')
    title(sprintf('%g Hz', fd(n)))
end
legend(hL, {'within all limits', sprintf('THD_i > %g %%', THDi_lim), ...
    sprintf('I_3 \\geq %g %% of %g A', Ih_lim, Iref), sprintf('I_5 \\geq %g %% of %g A', Ih_lim, Iref)}, ...
    'Location', 'southoutside', 'Orientation', 'horizontal')

%% Local functions

function Ih = currentHarmonics(t, i, f0, hMaxTHD)
%CURRENTHARMONICS rms value of the harmonics 1..hMaxTHD of f0 in i, from an
%FFT on an integer number of grid periods (no spectral leakage)
i = i(:);
Ts = t(2) - t(1);
nPeriod = round(1/(f0*Ts));
numPeriods = floor(numel(i)/nPeriod);
N = numPeriods*nPeriod;
I = fft(i(1:N))/N;
Ih = sqrt(2)*abs(I((1:hMaxTHD)*numPeriods + 1)).'; % [A rms]
end

function [P_h, Q_h] = harmonicPQ(t, v, i, f0, h)
%HARMONICPQ active and reactive power of the harmonics h of f0 (FFT method,
%same convention as Pfft/Qfft in fcn_save_PQ_point: P + jQ = V_h I_h* with
%rms phasors), computed on an integer number of grid periods (no leakage)
v = v(:); i = i(:);
Ts = t(2) - t(1);
nPeriod = round(1/(f0*Ts));
numPeriods = floor(numel(v)/nPeriod);
N = numPeriods*nPeriod;
V = fft(v(1:N))/N;
I = fft(i(1:N))/N;
k = h*numPeriods + 1;              % bin of harmonic h
S = 2*V(k).*conj(I(k));            % (sqrt(2)|V|)(sqrt(2)|I|) e^{j(angle V - angle I)}
P_h = real(S).';
Q_h = imag(S).';
end

function [idxStart, nPeriod] = startAtRisingZero(x, Ts, f0)
%STARTATRISINGZERO first sample of a rising zero crossing of the fundamental
%of x (phase from the first full grid period), and samples per grid period
nPeriod = round(1/(f0*Ts));
t = (0:nPeriod-1).' * Ts;
X1 = sum(x(1:nPeriod) .* exp(-1j*2*pi*f0*t)); % x1(t) = A cos(w t + angle(X1))
t0 = mod(-pi/2 - angle(X1), 2*pi) / (2*pi*f0); % w t0 + angle(X1) = -pi/2: rising zero crossing
idxStart = round(t0/Ts) + 1;
end

function plotScopeMimicryRegulation(figNum, filePath, f0, numPeriodsPlot)
%PLOTSCOPEMIMICRYREGULATION v_c regulation from the board ScopeMimicry, as in
%fcn_plot_scope_vc_regulation, on numPeriodsPlot grid periods starting at a
%rising zero crossing of v_ref
s = load(filePath, 't_sm', 'sm_sine', 'sm_Vgrid', 'sm_vc_error', 'sm_Vc_amplitude', 'sm_E_d', 'sm_E_q');
Ts = s.t_sm(2) - s.t_sm(1);
[i0, nPeriod] = startAtRisingZero(s.sm_sine(:), Ts, f0);
idx = i0 : i0 + numPeriodsPlot*nPeriod;
tMs = (s.t_sm(idx) - s.t_sm(i0)) * 1e3;
Vref = max(abs(s.sm_sine)); % [V peak] amplitude of the reference sine

figure(figNum), clf
tl = tiledlayout(4, 1, 'TileSpacing', 'compact');

ax(1) = nexttile(tl); hold on, grid on, box on
plot(tMs, s.sm_sine(idx), 'LineWidth', 1.2);
plot(tMs, s.sm_Vgrid(idx), 'LineWidth', 1.2);
ylabel('Voltage (V)');
legend('v_{ref}', 'v_c', 'Location', 'eastoutside');

ax(2) = nexttile(tl); hold on, grid on, box on
plot(tMs, s.sm_vc_error(idx), 'LineWidth', 1.2);
ylabel('Voltage (V)');
legend(sprintf('v_{ref} - v_c (rms %.3f V)', rms(s.sm_vc_error(idx))), 'Location', 'eastoutside');

ax(3) = nexttile(tl); hold on, grid on, box on
plot(tMs, s.sm_Vc_amplitude(idx), 'LineWidth', 1.2);
yline(Vref, '--k');
ylabel('Voltage (V peak)');
legend('|V_c|', 'V_{ref}', 'Location', 'eastoutside');

ax(4) = nexttile(tl); hold on, grid on, box on
plot(tMs, s.sm_E_d(idx), 'LineWidth', 1.2);
plot(tMs, s.sm_E_q(idx), 'LineWidth', 1.2);
ylabel('Error (V)');
legend(sprintf('E_d = V_{ref} - V_d (mean %+.3f V)', mean(s.sm_E_d(idx))), ...
    sprintf('E_q = 0 - V_q (mean %+.3f V)', mean(s.sm_E_q(idx))), 'Location', 'eastoutside');
xlabel('Time (ms)');

linkaxes(ax, 'x'), xlim(ax(1), [0 tMs(end)])
end

function plotPicoscopeVc(figNum, filePath, f0, numPeriodsPlot)
%PLOTPICOSCOPEVC v_c measured by PicoScope 1 with its fundamental, and the
%difference between both (distortion), on numPeriodsPlot grid periods
%starting at a rising zero crossing of the fundamental of v_c
s = load(filePath, 't_scope1', 'v_c', 'v_s');
Ts = s.t_scope1(2) - s.t_scope1(1);
v_c = s.v_c(:);
[i0, nPeriod] = startAtRisingZero(v_c, Ts, f0);
idx = i0 : i0 + numPeriodsPlot*nPeriod;
t = (s.t_scope1(idx) - s.t_scope1(i0));
tMs = t * 1e3;

% Fundamental of v_c, from the plotted periods (integer number of periods)
X1 = 2/(numPeriodsPlot*nPeriod) * sum(v_c(idx(1:end-1)) .* exp(-1j*2*pi*f0*t(1:end-1)));
v_c1 = abs(X1) * cos(2*pi*f0*t + angle(X1));

figure(figNum), clf
tl = tiledlayout(2, 1, 'TileSpacing', 'compact');

ax(1) = nexttile(tl); hold on, grid on, box on
plot(tMs, v_c(idx), 'LineWidth', 1.2);
plot(tMs, v_c1, '--k', 'LineWidth', 1);
ylabel('Voltage (V)');
legend('v_c', sprintf('v_{c,1} (fundamental, %.2f V peak)', abs(X1)), 'Location', 'eastoutside');

ax(2) = nexttile(tl); hold on, grid on, box on
plot(tMs, v_c(idx) - v_c1, 'LineWidth', 1.2);
ylabel('Voltage (V)');
legend(sprintf('v_c - v_{c,1} (rms %.3f V)', rms(v_c(idx) - v_c1)), 'Location', 'eastoutside');
xlabel('Time (ms)');

linkaxes(ax, 'x'), xlim(ax(1), [0 tMs(end)])
end

function plotTimeAndHarmonics(figNum, t, x, v_c, f0, numPeriodsPlot, hMax, name, unit)
%PLOTTIMEANDHARMONICS x in time on numPeriodsPlot grid periods (starting at a
%rising zero crossing of the fundamental of v_c), and the rms value of its
%harmonics of f0 (as fcn_plot_FFT) computed on all full periods of the capture
x = x(:);
Ts = t(2) - t(1);
[i0, nPeriod] = startAtRisingZero(v_c(:), Ts, f0);
idx = i0 : i0 + numPeriodsPlot*nPeriod;
tMs = (t(idx) - t(i0)) * 1e3;

% Harmonics: integer number of grid periods (no spectral leakage)
numPeriodsFFT = floor(numel(x)/nPeriod);
N = numPeriodsFFT*nPeriod;
X = abs(fft(x(1:N)))/N;
h = (0:hMax).';
Xh = X(h*numPeriodsFFT + 1);
Xh(2:end) = sqrt(2)*Xh(2:end); % rms value of each harmonic (DC: mean value)
THD = sqrt(sum(Xh(3:end).^2)) / Xh(2);

figure(figNum), clf
tl = tiledlayout(2, 1, 'TileSpacing', 'compact');

nexttile(tl); hold on, grid on, box on
plot(tMs, x(idx), 'LineWidth', 1.2);
xlim([0 tMs(end)])
ylabel(sprintf('%s (%s)', name, unit));
xlabel('Time (ms)');

nexttile(tl); hold on, grid on, box on
bar(h, Xh);
xlim([-0.5 hMax+0.5])
ylabel(sprintf('%s (%s rms)', name, unit));
xlabel(sprintf('Harmonic order (\\times %g Hz)', f0));
% legend(sprintf('THD = %.1f %%', 100*THD), 'Location', 'northeast');
end

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% figure_PP(1,'PQ_diagram_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(2,'reg_scopemimicry_lowpower_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(3,'reg_scopemimicry_highpower_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(4,'reg_picoscope_lowpower_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(5,'reg_picoscope_highpower_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(6,'current_format_harmonics_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(7,'voltage_format_harmonics_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(8,'powercalc_methods_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(9,'ripple_vc_20261203.png','width',8.75,'height',6) % Export to .png
% figure_PP(10,'PQ_diagram_h3_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(11,'PQ_diagram_h5_20261203.png','width',13.125,'height',12) % Export to .png
% figure_PP(12,'PQ_harmonic_limits_20261203.png','width',26.25,'height',10) % Export to .png
