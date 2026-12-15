function [] = fcn_step1_PQ_fullbridge_allconstraints_ideal_sw(p, scan, lim, opts)
%FCN_STEP1_PQ_FULLBRIDGE Gets main KPIs from simulation for defining Full
%bridge converter PQ diagram. Scans all the (M_p, phi_m) scope:
%   - one phi_m line at a time, from phim_min to phim_max
%   - on each line, M_p goes from Mp_min to Mp_max
%   - the scan does not stop on the constraints, it stops when phim_max and
%     Mp_max are reached
%   - finer step_M when we are in the 80% to 100% zone of a constraint
%   - the phi_m lines are independent, so they are simulated in parallel
%     (one line per worker) if opts.n_workers > 0

%% Extract parameters
% Simulation
Fnom = p.Fnom; %ac frequency [Hz]

% Scan
phim_min = scan.phim_min; %min modulation phase (phi_m)
phim_max = scan.phim_max; %max modulation phase (phi_m)
step_phi = scan.step_phim_init; %step of phi_m between lines

% Options
near = opts.near; %size of the zone near a constraint (0.2 = 80% to 100% zone)
save_file = opts.save_file; %file where the results are saved
n_workers = opts.n_workers; %number of parallel workers (0 = no parallel calculation)

%% phi_m lines to be scanned
phi_list = phim_min:step_phi:phim_max;
if(phi_list(end) < phim_max - 1e-9) %the last line is always phim_max
    phi_list = [phi_list, phim_max];
end

%% Parallel pool
if(n_workers > 0 && isempty(gcp('nocreate')))
    parpool('Processes', n_workers);
end

%initialize figure to verify PQ diagram in real time
figure(75), clf, axis square, hold on, grid on, box on

xlabel('$P_s$ [kW]','interpreter','latex')
ylabel('$Q_s$ [kVAr]','interpreter','latex')

xlim([-0.8, 0.8])
ylim([-0.8, 0.8])

%the workers send each simulated point to this queue to plot it in real time
q = parallel.pool.DataQueue;
afterEach(q, @(point) fcn_live_plot(point, near));

%% Scan: one phi_m line per loop (in parallel on the workers)
res_lines = cell(1, length(phi_list));
tic
parfor (j = 1:length(phi_list), n_workers)
    res_lines{j} = fcn_scan_line(phi_list(j), p, scan, lim, opts, q);
    disp(['phi_m = ', num2str(phi_list(j)*180/pi), ' deg done - ', num2str(length(res_lines{j}.M)), ' points'])
end
disp(['Scan finished: ', num2str(toc/60), ' min'])

%% Put the lines together (same arrays as before: one column per point)
M = []; phi_m = [];
P_alpha_beta = []; Q_alpha_beta = []; P_fft_50Hz = []; Q_fft_50Hz = [];
IL_ripple = []; dVcap = []; rmsIMOS = []; maxIMOS = []; rmsIL = []; maxIL = [];
Pdc_sim = []; Idc_sim = []; TJ = []; constraints = [];
for j = 1:length(res_lines)
    M = [M, res_lines{j}.M]; phi_m = [phi_m, res_lines{j}.phi_m];
    P_alpha_beta = [P_alpha_beta, res_lines{j}.P_alpha_beta]; Q_alpha_beta = [Q_alpha_beta, res_lines{j}.Q_alpha_beta];
    P_fft_50Hz = [P_fft_50Hz, res_lines{j}.P_fft_50Hz]; Q_fft_50Hz = [Q_fft_50Hz, res_lines{j}.Q_fft_50Hz];
    IL_ripple = [IL_ripple, res_lines{j}.IL_ripple]; dVcap = [dVcap, res_lines{j}.dVcap];
    rmsIMOS = [rmsIMOS, res_lines{j}.rmsIMOS]; maxIMOS = [maxIMOS, res_lines{j}.maxIMOS];
    rmsIL = [rmsIL, res_lines{j}.rmsIL]; maxIL = [maxIL, res_lines{j}.maxIL];
    Pdc_sim = [Pdc_sim, res_lines{j}.Pdc_sim]; Idc_sim = [Idc_sim, res_lines{j}.Idc_sim];
    TJ = [TJ, res_lines{j}.TJ]; constraints = [constraints, res_lines{j}.constraints];
end
k = length(M); %number of points

%variables used by step 2
Vs = p.Vs; U_dc = p.U_dc; Rf = p.Rf; Lf = p.Lf; f_switching = p.f_switching;
Mp_min = scan.Mp_min; Mp_max = scan.Mp_max;
If_lim = lim.If; IL_lim = lim.IL; Imos_lim = lim.Imos; Tj_lim = lim.Tj; T_A = lim.T_A;

%% Export data
clear res_lines q
save(save_file,'-v7.3')

end

%% ========================================================================
function res_line = fcn_scan_line(phimod_loop, p, scan, lim, opts, q)
%FCN_SCAN_LINE Scans one phi_m line: M_p from Mp_min to Mp_max, finer step
%in the 80% to 100% zone of a constraint

%% Extract parameters
% Simulation
latest_sim_name = p.sim_name; %simulink model
Vs = p.Vs; %ac source voltage [V peak]
Fnom = p.Fnom; %ac frequency [Hz]
U_dc = p.U_dc; %dc source voltage [V]
f_switching = p.f_switching; %switching frequency [Hz]
Rf = p.Rf; %filter resistance (ideal equations) [Ohm]
Lf = p.Lf; %filter inductance [H]
Ts = p.Ts; %simulation sample period [s]
Ts_log = p.Ts_log; %logging sample period [s]
N_avg = p.N_avg; %last grid periods used to calculate the power
sim_time = p.sim_time; %overall simulation time [s]

% Scan
Mp_min = scan.Mp_min; %min modulation amplitude (M_p)
Mp_max = scan.Mp_max; %max modulation amplitude (M_p)
step_M_init = scan.step_Mp_init; %initial step of M_p
step_M_fine = scan.step_Mp_fine; %finer step of M_p (80% zone of a constraint)

% Limits
If_lim = lim.If; %fuse current limit [A rms]
IL_lim = lim.IL; %inductance current limit [A rms]
Imos_lim = lim.Imos; %MOSFET current limit [A rms]
Tj_lim = lim.Tj; %MOSFET temperature limit [K]
T_A = lim.T_A; %ambient temperature [K]

% Options
sim_mode = opts.mode; %'simulink' or 'ideal' (ideal equations, to test the scan quickly)
near = opts.near; %size of the zone near a constraint (0.2 = 80% to 100% zone)

%% Prepare simulink model (on this worker)
addpath(fileparts(mfilename('fullpath'))) %functions of sim_PQ and the model
addpath(fullfile(fileparts(mfilename('fullpath')),'..','ideal_PQ')) %fcn_mphilines (ideal equations)

N_last = round(N_avg/(Fnom*Ts_log)); %nb of samples in the last N_avg grid periods
if strcmp(sim_mode,'simulink')
    % each worker uses its own folder for the simulink cache files
    if(~isempty(getCurrentTask()))
        Simulink.fileGenControl('set','CacheFolder',fullfile(tempdir,['slcache_worker' num2str(getCurrentTask().ID)]),'createDir',true);
    end

    % variables read by the model
    assignin('base','Vs',Vs); assignin('base','Fnom',Fnom); assignin('base','U_dc',U_dc);
    assignin('base','Ts',Ts); assignin('base','sim_time',sim_time);
    assignin('base','twist_freq_switching',f_switching); assignin('base','ron_FET',p.ron_FET);
    assignin('base','r_L',p.r_L); assignin('base','Lf',Lf); assignin('base','C',p.C);
    assignin('base','rC',p.rC); assignin('base','Cf',p.Cf); assignin('base','rCf',p.rCf);
    assignin('base','Lg',0); %inductance field of the Cf block (RC branch: not used, but must exist)

    % logging: keep only the last N_avg grid periods, one sample every Ts_log
    load_system(latest_sim_name);
    blk_tw = find_system(latest_sim_name,'SearchDepth',1,'BlockType','ToWorkspace');
    for i = 1:length(blk_tw)
        set_param(blk_tw{i},'MaxDataPoints',num2str(N_last),'Decimation',num2str(round(Ts_log/Ts)))
    end
end

%initialize loop parameters
k = 0; %initialize counter

Mmod_loop = Mp_min; %modulation amplitude at each loop (M_p)
step_M = step_M_init; %step in modulation amplitude at each loop
end_criteria = true; %variable that states the end of the line - true (continue), false (Mp_max reached)
M = []; %modulation amplitude array that saves all M_p scanned
phi_m = []; %modulation phase array that saves all phi_m scanned

%loop beginning
while(end_criteria)

    idx_done = find(round(M,6) == round(Mmod_loop,6));

    if(isempty(idx_done)) %verifies if the M_p point was already scanned in order to avoid over simulation
        %if the M_p point is NEW, we simulate it

        k = k+1; %update counter
        kk = k; %index of the current point

        %get input
        phi_m(k) = phimod_loop;
        M(k) = Mmod_loop;

        if strcmp(sim_mode,'simulink')
            %get X model state variables (with simulink simulation)
            blk = latest_sim_name + "/" + p.sine_block;
            set_param(blk,"Phase",string(phimod_loop))
            set_param(blk,"Amplitude",string(Mmod_loop))

            X_loop = sim(latest_sim_name);

            %get arrays from sim results - last N_avg grid periods only
            iL_sim = X_loop.i_L.signals.values(end-N_last+1:end); %inductor current
            vgrid_sim = X_loop.v_conv.signals.values(end-N_last+1:end); %ac grid voltage (v_conv is measured on the grid side)
            IMOS_sim = X_loop.i_MOS.signals.values(end-N_last+1:end); %mosfet current
            Vcap_sim = X_loop.v_cap.signals.values(end-N_last+1:end); %dc capacitor voltage
            Pdc_inst = X_loop.Pdc.signals.values(end-N_last+1:end); %dc-side power

            %get model output (P and Q for this point)
            [Pab, Qab, Pfft, Qfft] = fcn_GetPower_singlerun(vgrid_sim,iL_sim,Ts_log,Fnom,f_switching);

            %save out
            P_alpha_beta(k) = Pab; %active power
            Q_alpha_beta(k) = Qab; %reactive power
            P_fft_50Hz(k) = Pfft; %active power (50 Hz)
            Q_fft_50Hz(k) = Qfft; %reactive power (50 Hz)

            %calculate KPIs
            IL_ripple(k) = fcn_ripple_calc(iL_sim,f_switching,Ts_log); %inductor current ripple
            dVcap(k) = max(Vcap_sim)-min(Vcap_sim);
            rmsIMOS(k) = rms(IMOS_sim);
            maxIMOS(k) = max(abs(IMOS_sim));
            rmsIL(k) = rms(iL_sim);
            maxIL(k) = max(abs(iL_sim));
            Pdc_sim(k) = mean(Pdc_inst); %dc-side power in inverter convention

        else %ideal equations (no switching, L filter only): quick test of the scan
            [Pfft, Qfft] = fcn_mphilines(Vs,U_dc,Fnom,Rf,Lf,phimod_loop,Mmod_loop);
            P_alpha_beta(k) = Pfft; Q_alpha_beta(k) = Qfft;
            P_fft_50Hz(k) = Pfft; Q_fft_50Hz(k) = Qfft;
            rmsIL(k) = sqrt(Pfft^2+Qfft^2)/(Vs/sqrt(2));
            maxIL(k) = rmsIL(k)*sqrt(2);
            rmsIMOS(k) = rmsIL(k)/sqrt(2); %each MOSFET conducts half of the time
            maxIMOS(k) = maxIL(k);
            IL_ripple(k) = NaN; dVcap(k) = NaN;
            Pdc_sim(k) = Pfft + Rf*rmsIL(k)^2; %ac power + filter losses
        end

        Idc_sim(k) = Pdc_sim(k)/U_dc; %mean dc current
        TJ(k) = fcn_temperature_calc(rmsIL(k),U_dc,f_switching);

        %constraints: 0 on the limit, -0.2 at 80% of the limit
        constraints(1,k) = (rmsIL(k)-If_lim)/If_lim; %fuse current constraint
        constraints(2,k) = (rmsIL(k)-IL_lim)/IL_lim; %inductance current constraint
        constraints(3,k) = (rmsIMOS(k)-Imos_lim)/Imos_lim; %mosfet current constraint
        constraints(4,k) = (TJ(k)-Tj_lim)/(Tj_lim-T_A); %mosfet temperature constraint (temperature rise above T_A)

        %send the point to the real time figure
        send(q, [P_fft_50Hz(k), Q_fft_50Hz(k), max(constraints(:,k))])

    else %the point was already scanned: we only read its constraints
        kk = idx_done(1);
    end

    %choose the step of M_p for the next point
    if(any(constraints(:,kk) >= -near & constraints(:,kk) <= 0))
        %red point - in the 80% to 100% zone of at least one constraint: finer step
        step_M = step_M_fine;
    else
        %grey or black point - not in the 80% to 100% zone of any constraint: big step
        step_M = step_M_init;
    end

    %Update modulation amplitude for next loop
    if(step_M == step_M_init) %big step: goes to the next point of the grid Mp_min + n*step_M_init (keeps the same M_p values on all lines)
        Mmod_loop = Mp_min + (floor((Mmod_loop - Mp_min)/step_M_init + 1e-6) + 1)*step_M_init;
    else
        Mmod_loop = Mmod_loop + step_M;
    end

    %verify end of the line
    if(Mmod_loop > Mp_max + 1e-9)
        if(M(kk) < Mp_max - 1e-9) %the last point of the line is always Mp_max
            Mmod_loop = Mp_max;
        else %Mp_max reached: end of the line
            end_criteria = false;
        end
    end

end

%% Results of the line
res_line.M = M; res_line.phi_m = phi_m;
res_line.P_alpha_beta = P_alpha_beta; res_line.Q_alpha_beta = Q_alpha_beta;
res_line.P_fft_50Hz = P_fft_50Hz; res_line.Q_fft_50Hz = Q_fft_50Hz;
res_line.IL_ripple = IL_ripple; res_line.dVcap = dVcap;
res_line.rmsIMOS = rmsIMOS; res_line.maxIMOS = maxIMOS;
res_line.rmsIL = rmsIL; res_line.maxIL = maxIL;
res_line.Pdc_sim = Pdc_sim; res_line.Idc_sim = Idc_sim;
res_line.TJ = TJ; res_line.constraints = constraints;

end

%% ========================================================================
function fcn_live_plot(point, near)
%FCN_LIVE_PLOT Plots one point on the real time figure
%black x point - at least one constraint is activated (beyond its limit)
%red point - we are in the 80% to 100% zone of at least one constraint
%grey point - we are below the 80% to 100% zone of all constraints
figure(75)
if(point(3) > 0)
    plot(point(1)/1000, point(2)/1000, 'xk', 'MarkerSize', 5)
elseif(point(3) >= -near)
    plot(point(1)/1000, point(2)/1000, '.r', 'MarkerSize', 9)
else
    plot(point(1)/1000, point(2)/1000, '.', 'Color', "#EBEBEB", 'MarkerSize', 9)
end
drawnow limitrate
end
