%% plot_deadtime_figures.m
% Figures of the dead-time test of 2026-12-07 (points in this folder).
%   Figure 1: I3 at I1 = 5 A peak against the HRTIM dead time (Test A), with the
%             linear fit on 250-350 ns and the gate-driver floor.
%   Figure 2: shape of one grid period of i_c_pos (inverter line, highest point),
%             against time, for 20 ns, 350 ns and the compensation +1 (Cp).
% Same calculation as fcn_analyse_deadtime_test.m and the HTML report:
%   - FFT of i_c_pos over the whole record (integer number of 50 Hz periods),
%     peak amplitudes;
%   - I3 at I1 = 5 A interpolated on each line (theta = 0 and 180 deg).
% No titles: export with figure_PP if needed.

clear; clc;

%% Settings
f0      = 50;          % [Hz] grid frequency
I1_ref  = 5;           % [A peak] current at which the cases are compared
fitDT   = [250 300 350];          % [ns] dead times used for the linear fit
floorDT = {'DT20','DT100','DT20b'}; % cases below the driver dead time
driverBand = [160 240];           % [ns] UCC21222 dead time with R207 = 20 kOhm
waveCases  = {'DT20','DT350','Cp'};   % cases of figure 2 (no Cm)

folder = fileparts(mfilename('fullpath'));
if isempty(folder), folder = pwd; end

% case: label, colour, marker
cs = struct( ...
    'id',    {'DT20','DT100','DT20b','DT250','DT300','DT350','Cm','Cp'}, ...
    'label', {'20 ns','100 ns','20 ns (repeat)','250 ns','300 ns','350 ns','Cm (comp -1)','Cp (comp +1)'}, ...
    'col',   {[138 138 138],[138 138 138],[138 138 138],[106 171 241],[35 112 205],[14 61 126],[244 114 48],[0 184 148]}, ...
    'mk',    {'o','s','^','o','o','o','d','d'});
for k = 1:numel(cs), cs(k).col = cs(k).col / 255; end
cidx = @(id) find(strcmp({cs.id}, id));

%% Load the dead-time test points
files = dir(fullfile(folder, 'PQpoint_*DTtest_*.mat'));
n = numel(files);
pts = struct('file', {}, 'case', {}, 'dt', {}, 'line', {}, 'I1', {}, 'I3', {});
for k = 1:n
    f = fullfile(folder, files(k).name);
    d = load(f, 't_scope1', 'i_c_pos', 'dt_case', 'dt_theta', 'dead_time_ns');
    [I1, I3] = harmonics(d.t_scope1(:), d.i_c_pos(:), f0);
    pts(k).file = files(k).name;
    pts(k).case = char(d.dt_case);
    pts(k).dt   = double(d.dead_time_ns);
    pts(k).line = mod(round(double(d.dt_theta)), 360);
    pts(k).I1   = I1;
    pts(k).I3   = I3;
end
allCase = {pts.case}; allLine = [pts.line];
I1all = [pts.I1]; I3all = [pts.I3];

%% I3 at I1_ref, per case and line
groups = struct('case', {}, 'dt', {}, 'line', {}, 'I3ref', {});
for c = {cs.id}
    for l = [0 180]
        sel = strcmp(allCase, c{1}) & allLine == l;
        if ~any(sel), continue; end
        g.case = c{1}; g.dt = pts(find(sel, 1)).dt; g.line = l;
        g.I3ref = interp_at(I1all(sel), I3all(sel), I1_ref);
        groups(end+1) = g; %#ok<SAGROW>
    end
end
gCase = {groups.case};
caseMean = @(id) mean([groups(strcmp(gCase, id)).I3ref], 'omitnan');

% fit I3 = k*dt + b on 250-350 ns, floor = mean of the cases below the driver
fitMean = arrayfun(@(t) caseMean(sprintf('DT%d', t)), fitDT);
pf = polyfit(fitDT, fitMean, 1);
kFit = pf(1); bFit = pf(2);
base = mean(cellfun(caseMean, floorDT));
tFloor = (base - bFit) / kFit;
fprintf('Fit: I3 = %.2f mA/ns x (t_dead + %.0f ns); floor %.3f A at %.0f ns; ratio 350/floor %.2f\n', ...
    1e3*kFit, bFit/kFit, base, tFloor, caseMean('DT350')/base);

%% Figure 1: I3 at I1 = 5 A against the HRTIM dead time
fig1Cases = {'DT20','DT100','DT250','DT300','DT350'};
xShift = struct('DT20b', -8);   % [ns] so the markers at 20 ns do not overlap

figure(1), clf, hold on, box on, grid on
yMax = 1.1 * max([groups.I3ref]) + 0.05;
patch(driverBand([1 2 2 1]), [0 0 yMax yMax], [0.92 0.92 0.92], ...
    'EdgeColor', 'none', 'HandleVisibility', 'off');
text(mean(driverBand), 0.97*yMax, sprintf('driver %d-%d ns', driverBand), ...
    'HorizontalAlignment', 'center', 'Color', [0.35 0.35 0.35]);

tm = 0:1:380;
hFit = plot(tm, kFit*max(tm, tFloor) + bFit, 'k-', 'LineWidth', 1.5);
plot([0 tFloor], [bFit kFit*tFloor + bFit], 'k--', 'LineWidth', 1, 'HandleVisibility', 'off');
text(8, bFit - 0.035, sprintf('fit extended: %.2f A at 0 ns', bFit), 'Color', [0.35 0.35 0.35]);

hM = gobjects(numel(fig1Cases), 1);
for j = 1:numel(fig1Cases)
    id = fig1Cases{j}; c = cs(cidx(id));
    dx = 0; if isfield(xShift, id), dx = xShift.(id); end
    gs = groups(strcmp(gCase, id));
    for g = gs   % each line: small marker (inverter left, rectifier right)
        plot(g.dt + dx + 4*(g.line == 180) - 4*(g.line == 0), g.I3ref, c.mk, ...
            'MarkerSize', 5, 'MarkerFaceColor', c.col, 'MarkerEdgeColor', 'none', ...
            'HandleVisibility', 'off');
    end
    % mean of the two lines: large marker
    hM(j) = plot(gs(1).dt + dx, caseMean(id), c.mk, 'MarkerSize', 10, ...
        'MarkerFaceColor', c.col, 'MarkerEdgeColor', 'w', 'LineWidth', 1);
end

% direct labels
lab = {'DT100', -58, 0.05, '\leq100 ns: driver floor', 'left'; ...
       'DT250', 10, 0,      '250 ns', 'left'; ...
       'DT300', 10, 0,      '300 ns', 'left'; ...
       'DT350', -12, 0,     '350 ns', 'right'};
for j = 1:size(lab, 1)
    id = lab{j,1};
    dx = 0; if isfield(xShift, id), dx = xShift.(id); end
    text(groups(find(strcmp(gCase, id), 1)).dt + dx + lab{j,2}, caseMean(id) + lab{j,3}, lab{j,4}, ...
        'HorizontalAlignment', lab{j,5});
end

xlim([0 400]), ylim([0 yMax])
xlabel('HRTIM dead time setting (ns)')
ylabel(sprintf('I_3 at I_1 = %g A (A peak)', I1_ref))
legend([hM; hFit], [cellfun(@(id) cs(cidx(id)).label, fig1Cases, 'UniformOutput', false), ...
    {'fit with driver floor'}], 'Location', 'southeast')

%% Figure 2: one grid period of i_c_pos against time (inverter line, highest point)
figure(2), clf, hold on, box on, grid on
T = 1 / f0;
hW = gobjects(numel(waveCases), 1);
for j = 1:numel(waveCases)
    id = waveCases{j}; c = cs(cidx(id));
    sel = find(strcmp(allCase, id) & allLine == 0);
    [~, m] = max(I1all(sel));
    d = load(fullfile(folder, pts(sel(m)).file), 't_scope1', 'i_c_pos');
    [tp, ip] = one_period(d.t_scope1(:), d.i_c_pos(:), f0);
    hW(j) = plot(1e3*tp, ip, '-', 'Color', c.col, 'LineWidth', 1.5);
    fprintf('Figure 2, %s: %s (I1 = %.2f A)\n', id, pts(sel(m)).file, I1all(sel(m)));
end
tc = linspace(0, T, 500);
hC = plot(1e3*tc, cos(2*pi*f0*tc), 'k:', 'LineWidth', 1);
xlim([0 1e3*T])
xlabel('Time (ms)')
ylabel('i_{c,pos} / I_1')
legend([hW; hC], [cellfun(@(id) cs(cidx(id)).label, waveCases, 'UniformOutput', false), {'cosine'}], ...
    'Location', 'south', 'Orientation', 'horizontal')

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

figure_PP(1,'deadtime_20261207.png','width',8.75,'height',6) % Export to .png
figure_PP(2,'deadtime_current_20261207.png','width',8.75,'height',6) % Export to .png
%% Local functions
function [I1, I3] = harmonics(t, i, f0)
% peak amplitudes of the 1st and 3rd harmonics, over an integer number of periods
    dt = median(diff(t)); nper = round(1 / (f0 * dt)); ncyc = floor(numel(i) / nper);
    N = ncyc * nper; I = fft(i(1:N) - mean(i(1:N))) * 2 / N;
    I1 = abs(I(ncyc + 1)); I3 = abs(I(3*ncyc + 1));
end

function y = interp_at(x, v, x0)
    [x, iu] = unique(x); v = v(iu);
    if numel(x) < 2 || x0 < min(x) || x0 > max(x), y = NaN; return; end
    y = interp1(x, v, x0, 'linear');
end

function [tp, ip] = one_period(t, i, f0)
% mean period of i over the record, divided by its fundamental amplitude,
% shifted so that t = 0 at the positive peak of the fundamental
    dt = median(diff(t)); nper = round(1 / (f0 * dt)); ncyc = floor(numel(i) / nper);
    N = ncyc * nper; i = i(1:N) - mean(i(1:N));
    ip = mean(reshape(i, nper, ncyc), 2);
    X = fft(ip) * 2 / nper; X1 = X(2);
    k0 = round(mod(-angle(X1), 2*pi) / (2*pi) * nper);   % sample of the fundamental peak
    ip = circshift(ip, -k0) / abs(X1);
    ip = [ip; ip(1)];                  % close the period
    tp = (0:nper)' * dt;
end
