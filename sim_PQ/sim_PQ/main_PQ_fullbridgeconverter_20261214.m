%% Clean everything
close all, clear all, clc

% 20260302, ana-luiza.haas-bezerra@centralesupelec.fr - Version 1
% 20260319, ana-luiza.haas-bezerra@centralesupelec.fr - Updated to be in
% Bogdan's format
% 20261214 - Scan of the whole (M_p, phi_m) box defined from the ideal PQ
% diagram (ideal_PQ folder), finer step in the 80% zone of every
% constraint, power from the last N_avg grid periods only.

%% Inputs

% Simulation file
% p.sim_name = 'FBconverter_200kHz_ideal_20260421'; p.sine_block = 'Sine Wave1'; % ideal switches
p.sim_name = 'PQ_FBconverter_TWIST200kHz_noRL_20261020'; % TWIST MOSFETs + body diodes
p.sine_block = 'Sine Wave';     % name of the modulation sine block in the model
% noRL model: its InitFcn sets the TWIST parameters (twist_*), so ron_FET,
% r_L, Lf, C, rC, Cf and rCf below are NOT used by that model (only by the
% ideal equations). The AC source amplitude is fixed in the model (16.97 V).

% External AC parameters
p.Fnom = 50;                    % ac frequency [Hz]
p.Vs_rms = 12;                  % ac source voltage [V rms]
p.Vs = p.Vs_rms*sqrt(2);        % ac source voltage [V peak] (AC Voltage Source amplitude)

% External DC parameters
p.U_dc = 40;                    % dc source voltage [V]

% Converter and PWM parameters (TWIST) - all passed to the Simulink model
p.f_switching = 200e3;          % switching frequency [Hz] (twist_freq_switching)
p.ron_FET = 0.016;              % MOSFET on resistance [Ohm]
p.r_L = 20e-3;                  % resistance of each low-side inductor [Ohm]
p.Lf = 2*33e-6;                 % total filter inductance (2 x 33 uH) [H]
p.C = 33e-6*4 + 4.7e-6*12;      % DC (high-side) capacitance [F]
p.rC = 0.1;                     % DC capacitance ESR [Ohm]
p.Cf = 3*4.7e-6;        % low-side capacitance [F]
p.rCf = 1e-7;                 % low-side capacitance resistance [Ohm]
p.Rf = 2*(p.ron_FET + p.r_L);   % filter resistance seen by the ideal equations [Ohm]

% Simulation times
p.Ts = 1e-8;                    % [s] simulation sample period (>= 20 ns gives errors up to 5% on I_L)
p.Ts_log = 1e-7;                % [s] logging period (decimation of To Workspace)
p.N_trans = 1;                  % grid periods discarded (transient, L/R = 0.9 ms: settled after 1 period)
p.N_avg = 5;                    % last grid periods used to compute the power (1 gives the same result, 3x faster)
p.sim_time = (p.N_trans + p.N_avg)/p.Fnom;   % [s] overall simulation time

%% Limits considered in the PQ diagram
lim.If = 7;                     % low-side fuse current limit [A rms]
lim.IL = 13;                    % low-side inductance current limit [A rms]
lim.Imos = 40;                  % MOSFET current limit [A rms]
lim.Tj = 175 + 273.15;          % MOSFET junction temperature limit [K]
lim.T_A = 323;                  % ambient temperature of the thermal model [K]
lim.Iac = 15;                   % ac-side current limit [A rms] - external, ideal border only (not in the search)
lim.Idc = 10;                   % dc-side current limit [A] - external, ideal border only (not in the search)
lim.Iripple = 1.5;              % inductance current ripple limit [App] - not used

%% Scan of the PQ diagram
scan.Mp_max = 0.58;             % max modulation amplitude (M_p)
scan.Mp_min = 0.22;             % min modulation amplitude (M_p)
scan.phim_max = 22*pi/180;      % max modulation phase (phi_m)
% scan.phim_min = 21*pi/180;     % min modulation phase (phi_m)
scan.phim_min = 0*pi/180;     % min modulation phase (phi_m)

% Steps checked with the ideal-equation dry run (opts.mode = 'ideal'):
%   0.005 / 0.5deg coarse, 0.001 / 0.1deg fine          : 7039 points, borders within 0.6 VA
%   0.01 / 1deg coarse, 0.0025 / 0.25deg fine (below)   : 1680 points, within 1.7 VA
scan.step_Mp_init = 0.01;             % coarse step of M_p (~45 VA)
scan.step_Mp_fine = 0.0025;           % fine step of M_p (80% zone of a constraint)
scan.step_phim_init = 1*pi/180;       % coarse step of phi_m (~34 VA)
scan.step_phim_fine = 0.25*pi/180;    % fine step of phi_m (not used)

%% Options
opts.mode = 'simulink';         % 'simulink' or 'ideal' (quick test of the scan with the ideal equations)
opts.near = 0.1;                % 80% zone: -0.2 <= constraint <= 0
opts.n_workers = 6;             % parallel workers, one phi_m line per worker (0 = no parallel calculation; max 6 with the local profile)
opts.save_file = ['PQscan_' p.sim_name '_' char(datetime('today','Format','yyyyMMdd')) '.mat'];

%% Calculate data
fcn_step1_PQ_fullbridge_allconstraints_ideal_sw(p, scan, lim, opts);

%% Extract and plot
fcn_step2_PQ_fullbridge(opts.save_file);
