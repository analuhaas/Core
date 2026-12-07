function R = fcn_analyse_deadtime_test(folders, varargin)
%FCN_ANALYSE_DEADTIME_TEST tests whether the 3rd harmonic of i_c_pos comes from the
%dead time, from the points saved by main_supervisor_script_deadtimetest_HAAS_20261207.m
%   R = fcn_analyse_deadtime_test(folders)
%   R = fcn_analyse_deadtime_test(folders, 'I1_ref', 5, 'plots', true)
%
%   folders  a folder, or a cell array of folders, with the PQpoint_*.mat files
%            (subfolders included). Protocol: DEADTIME_TEST.md.
%
%   Files used: those with the variable dead_time_ns (saved by the dead-time test).
%   With 'legacy', true, the old "PQ search" files are also used, with the boot
%   dead time ('dt_boot_ns', 20 ns).
%
%   Per file, over the whole PicoScope record (integer number of 50 Hz periods):
%     I1, I3, I5, I7  peak amplitudes of the harmonics of i_c_pos [A]
%     ph3             phase of I3 relative to 3 x phase of I1 [deg, cosine reference]
%     P3              3rd harmonic power at v_c [W], > 0: from the inverter to the PA
%     clamp           how much the current is pulled toward zero where |i_fund| < I1/2 [A]
%   The dead time seen by the bridge is dt_eff = max(dead_time_ns, 200 ns): the
%   UCC21222 gate driver adds its own 200 ns (R207 = 20 kOhm, 160 to 240 ns).
%
%   Per group (HRTIM dead time, Udc, compensation), I3 is interpolated at the same
%   fundamental current I1_ref (default 5 A peak), on each angle line, then averaged
%   over the lines. Then the predictions of DEADTIME_TEST.md are checked.
%
%   R.points  table, one row per file
%   R.groups  table, one row per group
%   R.verdict text

p = inputParser;
p.addParameter('I1_ref', 5);          % [A peak] current at which the groups are compared
p.addParameter('f_grid', 50);         % [Hz]
p.addParameter('driver_dt_ns', 200);  % [ns] dead time of the gate driver (R207 = 20 kOhm)
p.addParameter('dt_boot_ns', 20);     % [ns] HRTIM dead time of the files without dead_time_ns
p.addParameter('legacy', false);      % true: also use the old "PQ search" files
p.addParameter('plots', true);
p.parse(varargin{:});
o = p.Results;

if ischar(folders) || isstring(folders), folders = cellstr(folders); end
files = [];
for k = 1:numel(folders)
    files = [files; dir(fullfile(folders{k}, '**', 'PQpoint_*.mat'))]; %#ok<AGROW>
end

% keep the dead-time test points (and the old PQ search points if asked)
keep = false(numel(files), 1);
for k = 1:numel(files)
    f = fullfile(files(k).folder, files(k).name);
    v = who('-file', f);
    if ismember('dead_time_ns', v)
        keep(k) = true;
    elseif o.legacy && ismember('stage', v)
        s = load(f, 'stage');
        keep(k) = strcmp(string(s.stage), "PQ search");
    end
end
files = files(keep);
if isempty(files), error('No dead-time test point (variable dead_time_ns) in the given folder(s).'); end

n = numel(files);
c = cell(n, 1); z = nan(n, 1);
P = table(c, z, z, zeros(n,1), c, z, z, z, z, z, z, z, z, z, z, z, z, z, z, z, ...
    'VariableNames', {'file','dt_ns','dt_eff','comp','run','theta','Udc','Udc_grp','Mp','phi_m', ...
                      'I1','I3','I5','I7','I3_pct','ph3','P3','P1','clamp','Vc3'});

for k = 1:n
    f = fullfile(files(k).folder, files(k).name);
    d = load(f);
    P.file{k} = files(k).name;
    if isfield(d, 'dead_time_ns'), P.dt_ns(k) = double(d.dead_time_ns); else, P.dt_ns(k) = o.dt_boot_ns; end
    P.dt_eff(k) = max(P.dt_ns(k), o.driver_dt_ns);
    if isfield(d, 'dt_comp'), P.comp(k) = double(d.dt_comp); end
    if isfield(d, 'dt_case'), P.run{k} = char(d.dt_case); else, P.run{k} = 'legacy'; end
    if isfield(d, 'dt_theta'), P.theta(k) = double(d.dt_theta); else, P.theta(k) = 0; end
    P.Udc(k) = double(d.Udc_mean);
    P.Udc_grp(k) = 5 * round(P.Udc(k) / 5);
    P.Mp(k) = double(d.Mp); P.phi_m(k) = double(d.phi_m);

    t = d.t_scope1(:); i = d.i_c_pos(:); v = d.v_c(:);
    dt = median(diff(t));
    nper = round(1 / (o.f_grid * dt));
    ncyc = floor(numel(i) / nper);
    N = ncyc * nper;
    I = fft(i(1:N) - mean(i(1:N))) * 2 / N;
    V = fft(v(1:N) - mean(v(1:N))) * 2 / N;
    h = @(X, m) X(m * ncyc + 1);           % bin of harmonic m

    P.I1(k) = abs(h(I,1)); P.I3(k) = abs(h(I,3));
    P.I5(k) = abs(h(I,5)); P.I7(k) = abs(h(I,7));
    P.I3_pct(k) = 100 * P.I3(k) / P.I1(k);
    P.ph3(k) = wrapdeg(rad2deg(angle(h(I,3)) - 3 * angle(h(I,1))));
    P.P1(k) = 0.5 * real(h(V,1) * conj(h(I,1)));
    P.P3(k) = 0.5 * real(h(V,3) * conj(h(I,3)));
    P.Vc3(k) = abs(h(V,3));

    % zero-crossing clamp: residual opposed to the sign of the fundamental
    th = 2 * pi * o.f_grid * (t(1:N) - t(1)) + angle(h(I,1));
    ifund = P.I1(k) * cos(th);
    r = i(1:N) - mean(i(1:N)) - ifund;
    near = abs(ifund) < 0.5 * P.I1(k);
    P.clamp(k) = -mean(r(near) .* sign(ifund(near)));
end

% ---- groups: I3 at the same fundamental current ------------------------------
[G, dtg, ug, cg] = findgroups(P.dt_ns, P.Udc_grp, P.comp);
ng = max(G);
z = nan(ng, 1);
S = table(dtg, max(dtg, o.driver_dt_ns), ug, cg, z, z, z, z, z, z, z, ...
    'VariableNames', {'dt_ns','dt_eff','Udc','comp','n_points','I1_max','I3_at_ref','I3_pct_at_ref', ...
                      'clamp_at_ref','ph3_med','P3_min'});
for g = 1:ng
    q = P(G == g, :);
    S.n_points(g) = height(q);
    S.I1_max(g) = max(q.I1);
    S.I3_at_ref(g) = at_ref(q, 'I3', o.I1_ref);
    S.I3_pct_at_ref(g) = 100 * S.I3_at_ref(g) / o.I1_ref;
    S.clamp_at_ref(g) = at_ref(q, 'clamp', o.I1_ref);
    big = q.I1 > 0.4 * o.I1_ref;
    if any(big)   % NaN if the group has no point above 0.4 I1_ref (case stopped early)
        S.ph3_med(g) = median(q.ph3(big));
        S.P3_min(g) = min(q.P3(big));
    end
end

% ---- decision -------------------------------------------------------------------
txt = {};
add = @(varargin) sprintf(varargin{:});
txt{end+1} = add(['Comparison at I1 = %.1f A peak (fundamental of i_c_pos). Bridge dead time = ' ...
    'max(HRTIM, %d ns of the gate driver).'], o.I1_ref, o.driver_dt_ns);
if any(isnan(S.I3_at_ref))
    txt{end+1} = add(['Some groups do not reach I1 = %.1f A: their I3_at_ref is NaN. ' ...
        'Call again with a lower ''I1_ref''.'], o.I1_ref);
end

verdicts = {};
P0 = P(P.comp == 0, :);
[~, iu] = max(accumarray(findgroups(P0.Udc_grp), 1));
uu = unique(P0.Udc_grp); u0 = uu(iu);
A = sortrows(S(S.Udc == u0 & S.comp == 0 & ~isnan(S.I3_at_ref), :), 'dt_ns');

% Driver floor: HRTIM dead times below the driver dead time must give the same I3
F = A(A.dt_ns < 0.8 * o.driver_dt_ns, :);
if height(F) >= 2
    spread = 100 * (max(F.I3_at_ref) - min(F.I3_at_ref)) / mean(F.I3_at_ref);
    txt{end+1} = add('Driver floor (Udc = %d V): HRTIM %s ns give I3 = %s A, spread %.0f %%.', u0, ...
        strjoin(arrayfun(@num2str, F.dt_ns', 'UniformOutput', false), '/'), ...
        strjoin(arrayfun(@(x) sprintf('%.3f', x), F.I3_at_ref', 'UniformOutput', false), ' / '), spread);
    if spread <= 15
        verdicts{end+1} = 'Floor: CONFIRMED (below 200 ns the HRTIM dead time changes nothing)';
    else
        verdicts{end+1} = 'Floor: NOT confirmed (I3 changes below 200 ns: check R207 and the drift)';
    end
end

% Test A: I3 against the bridge dead time, at the most common Udc
E = unique(A.dt_eff);
if numel(E) >= 2
    I3e = arrayfun(@(e) mean(A.I3_at_ref(A.dt_eff == e)), E);
    pf = polyfit(E, I3e, 1);
    tc = -pf(2) / pf(1);                         % I3 = k (dt_eff - tc)
    ratio = I3e(end) / I3e(1);
    pred_lo = E(end) / E(1);                     % tc = 0
    pred_hi = (E(end) - 100) / (E(1) - 100);     % tc = 100 ns (commutation time)
    if pf(1) > 1e-5   % [A/ns] the fit means something only if I3 grows with the dead time
        fit_txt = add('Linear fit: I3 = %.4f A/ns x (dt_eff - %.0f ns).', pf(1), tc);
    else
        fit_txt = 'Linear fit: no slope.';
    end
    txt{end+1} = add(['Test A (Udc = %d V): bridge dead time %d -> %d ns, I3 %.3f -> %.3f A, ratio %.2f. ' ...
        'Dead time predicts %.2f to %.2f. %s'], ...
        u0, E(1), E(end), I3e(1), I3e(end), ratio, pred_lo, pred_hi, fit_txt);
    if ratio >= 1 + 0.5 * (pred_lo - 1)
        verdicts{end+1} = 'A: PASS (I3 follows the dead time)';
    elseif ratio < 1.15
        verdicts{end+1} = 'A: FAIL (I3 does not depend on the dead time)';
    else
        verdicts{end+1} = 'A: UNCLEAR (I3 grows, but less than predicted)';
    end
else
    txt{end+1} = add('Test A: needs at least two bridge dead times (HRTIM above %d ns) that reach I1_ref.', o.driver_dt_ns);
end

% Test B: Udc sweep (other sessions at another DC voltage), at the most common dead time
[~, id] = max(accumarray(findgroups(P0.dt_eff), 1));
dd = unique(P0.dt_eff); d0 = dd(id);
B = S(S.dt_eff == d0 & S.comp == 0 & ~isnan(S.I3_at_ref), :);
Ub = unique(B.Udc);
if numel(Ub) >= 2
    I3u = arrayfun(@(u) mean(B.I3_at_ref(B.Udc == u)), Ub);
    ratio = I3u(end) / I3u(1);
    pred = Ub(end) / Ub(1);
    txt{end+1} = add(['Test B (bridge dead time %d ns): Udc %d -> %d V, I3 %.3f -> %.3f A, ratio %.2f. ' ...
        'Dead time predicts up to %.2f (less if the diode drops matter).'], ...
        d0, Ub(1), Ub(end), I3u(1), I3u(end), ratio, pred);
    if ratio >= 1 + 0.5 * (pred - 1)
        verdicts{end+1} = 'B: PASS (I3 follows Udc)';
    elseif ratio < 1.1
        verdicts{end+1} = 'B: FAIL (I3 does not depend on Udc)';
    else
        verdicts{end+1} = 'B: UNCLEAR';
    end
else
    txt{end+1} = 'Test B: needs sessions at two DC voltages (run the script again at 30 V and 50 V).';
end

% Test C: compensation, against the same dead time and Udc without it
Cg = S(S.comp ~= 0, :);
for g = 1:height(Cg)
    ref = S(S.comp == 0 & S.dt_ns == Cg.dt_ns(g) & S.Udc == Cg.Udc(g), :);
    if isempty(ref) || isnan(ref.I3_at_ref(1)) || isnan(Cg.I3_at_ref(g))
        txt{end+1} = add('Test C (compensation %+d): no reference at the same dead time and Udc, or I1_ref not reached.', Cg.comp(g));
        continue
    end
    ratio = Cg.I3_at_ref(g) / ref.I3_at_ref(1);
    txt{end+1} = add('Test C (compensation %+d, HRTIM %d ns, %d V): I3 = %.3f A against %.3f A without, ratio %.2f.', ...
        Cg.comp(g), Cg.dt_ns(g), Cg.Udc(g), Cg.I3_at_ref(g), ref.I3_at_ref(1), ratio);
    if ratio <= 0.5
        verdicts{end+1} = add('C%+d: PASS (the compensation removes most of I3: right sign)', Cg.comp(g));
    elseif ratio >= 1.3
        verdicts{end+1} = add('C%+d: wrong sign (I3 grows, as with a longer dead time: also supports the hypothesis)', Cg.comp(g));
    else
        verdicts{end+1} = add('C%+d: small effect', Cg.comp(g));
    end
end

% Drift: the same conditions run twice (DT20 and DT20b)
for g = 1:ng
    q = P(G == g, :);
    runs = unique(q.run);
    if numel(runs) < 2, continue; end
    v = cellfun(@(r) at_ref(q(strcmp(q.run, r), :), 'I3', o.I1_ref), runs);
    spread = 100 * (max(v) - min(v)) / mean(v, 'omitnan');
    txt{end+1} = add('Drift check (HRTIM %d ns, %d V, runs %s): I3 = %s A, spread %.0f %%%s.', ...
        S.dt_ns(g), S.Udc(g), strjoin(runs', '/'), strjoin(arrayfun(@(x) sprintf('%.3f', x), v', 'UniformOutput', false), ' / '), ...
        spread, ternary(spread > 15, ' (more than 15 %: the bench drifted, compare the runs with care)', ''));
end

% Checks on every group
if all(S.P3_min(~isnan(S.P3_min)) > 0)
    txt{end+1} = 'Check: P3 > 0 at every point above 0.4 I1_ref: the 3rd harmonic comes from the inverter side.';
else
    txt{end+1} = 'Check: P3 < 0 at some points: part of the 3rd harmonic comes from the PA side. Look at R.points.';
end
txt{end+1} = add('Check: zero-crossing clamp at I1_ref per group (A): %s.', ...
    strjoin(arrayfun(@(g) sprintf('%s: %.3f', grp_label(S, g), S.clamp_at_ref(g)), ...
    1:ng, 'UniformOutput', false), ', '));
if ~isempty(verdicts)
    txt{end+1} = ['Verdict: ' strjoin(verdicts, '; ') '.'];
end

R.points = P; R.groups = S; R.verdict = strjoin(txt, newline);
disp(S); fprintf('%s\n', R.verdict);

% ---- plots ------------------------------------------------------------------------
if o.plots
    lab = arrayfun(@(g) grp_label(S, g), 1:ng, 'UniformOutput', false);
    figure('Name', 'Dead-time test'); tiledlayout(2, 2);

    nexttile; hold on; box on;
    for g = 1:ng
        q = sortrows(P(G == g, :), 'I1');
        plot(q.I1, q.I3, 'o');
    end
    xline(o.I1_ref, ':'); xlabel('I_1 (A peak)'); ylabel('I_3 (A peak)');
    title('3rd harmonic vs fundamental'); legend(lab, 'Location', 'northwest');

    nexttile; hold on; box on;
    for u = unique(S.Udc(S.comp == 0))'
        q = sortrows(S(S.Udc == u & S.comp == 0, :), 'dt_ns');
        plot(q.dt_ns, q.I3_at_ref, 'o-', 'DisplayName', sprintf('%d V', u));
    end
    xline(o.driver_dt_ns, ':', 'gate driver', 'HandleVisibility', 'off');
    xlim([0, max(S.dt_ns) * 1.1]); ylim([0, inf]);
    xlabel('HRTIM dead time (ns)'); ylabel(sprintf('I_3 at I_1 = %.1f A', o.I1_ref));
    title('Test A: dead time'); legend('Location', 'northwest');

    nexttile; hold on; box on;
    for dtv = unique(S.dt_eff(S.comp == 0))'
        q = sortrows(S(S.dt_eff == dtv & S.comp == 0, :), 'Udc');
        plot(q.Udc, q.I3_at_ref, 'o-', 'DisplayName', sprintf('bridge %d ns', dtv));
    end
    xlim([0, max(S.Udc) * 1.1]); ylim([0, inf]);
    xlabel('U_{dc} (V)'); ylabel(sprintf('I_3 at I_1 = %.1f A', o.I1_ref));
    title('Test B: DC voltage'); legend('Location', 'northwest');

    % normalised waveform of the highest-current point of each group
    nexttile; hold on; box on;
    for g = 1:ng
        rows = find(G == g);
        [~, j] = max(P.I1(rows));
        w = files(rows(j));
        d = load(fullfile(w.folder, w.name));
        [phd, ir] = one_period(d.t_scope1(:), d.i_c_pos(:), o.f_grid);
        plot(phd, ir);
    end
    plot(0:360, cosd(0:360), 'k:');
    xlabel('phase of the fundamental (deg)'); ylabel('i / I_1');
    title('Current shape (highest point of each group)'); legend([lab, {'sine'}]);
end
end

% -----------------------------------------------------------------------------------
function y = at_ref(q, var, x0)
% value of var at I1 = x0, interpolated on each angle line, averaged over the lines
    th = unique(q.theta);
    v = nan(numel(th), 1);
    for j = 1:numel(th)
        w = q(q.theta == th(j), :);
        v(j) = interp_at(w.I1, w.(var), x0);
    end
    y = mean(v, 'omitnan');
end

function y = interp_at(x, v, x0)
    [x, iu] = unique(x); v = v(iu);
    if numel(x) < 2 || x0 < min(x) || x0 > max(x), y = NaN; return; end
    y = interp1(x, v, x0, 'linear');
end

function s = grp_label(S, g)
    s = sprintf('%d ns, %d V', S.dt_ns(g), S.Udc(g));
    if S.comp(g) ~= 0, s = sprintf('%s, comp %+d', s, S.comp(g)); end
end

function r = ternary(c, a, b)
    if c, r = a; else, r = b; end
end

function a = wrapdeg(a)
    a = mod(a + 180, 360) - 180;
end

function [phd, ir] = one_period(t, i, f)
% average period of i, normalised by its fundamental, against the fundamental phase
    dt = median(diff(t)); nper = round(1 / (f * dt)); ncyc = floor(numel(i) / nper);
    N = ncyc * nper; i = i(1:N) - mean(i(1:N));
    I = fft(i) * 2 / N; I1 = I(ncyc + 1);
    th = mod(rad2deg(2 * pi * f * (t(1:N) - t(1)) + angle(I1)), 360);
    edges = 0:2:360; [~, ~, b] = histcounts(th, edges);
    ir = accumarray(b(b > 0), i(b > 0), [numel(edges) - 1, 1], @mean) / abs(I1);
    phd = edges(1:end-1)' + 1;
end
