%% Clean everything
close all, clear all, clc

% 20260302, ana-luiza.haas-bezerra@centralesupelec.fr - Version 1
% 20260319, ana-luiza.haas-bezerra@centralesupelec.fr - Updated to be in
% Bogdan's format

%% Inputs

%Simulation files
latest_sim_name = 'FBconverter_200kHz_ideal_20260421'; 

% External AC parameters
Fnom = 50; %ac frequency [Hz]
Vs_rms = 12; %ac source voltage [Vrms]

% External parameters DC
U_dc = 40; %dc source voltage [V]
source_V = U_dc; %initial capacitor voltage [V]

% Converter and PWM parameters
f_switching = 200e3; %TWIST switching frequency [Hz]
twist_low_side_L = 33e-6; %declared in the simulink model as well - doesn't change simulink parameter
twist_low_side_rL = 20e-3; %declared in the simulink model as well - doesn't change simulink parameter
twist_FET_Ron = 0.016; %declared in the simulink model as well - doesn't change simulink parameter
Rf = 2*(twist_FET_Ron + twist_low_side_rL); %resistance used to calculate theorical PQ diagram
Lf = twist_low_side_L*2; %inductance used to calculate theorical PQ diagram

% Limits considered in the PQ diagram
Iac_limit = 15; %ac-side current limit [A] - AC grid external limit
If_lim = 7; %low-side fuse current limit [A rms]
Il_lim = 13; %low-side inductance current limit [A rms]
Imos_lim = 40; %MOSFET current limit [A rms]
Iripple_lim = 1.5; %inductance current ripple limit [App]
Tj_lim = 448; %MOSFET temperature limit [K]

%Simulation times
sim_time = 7*(1/Fnom); % [s] Overall simulation time
Ts = 1e-8; % [s] Simulation sample period
%% Variables

%initial modulation parameters
Mp_init = Vs_rms*sqrt(2)/Vdc; %initial modulation amplitude (M_p)
phim_init = 0; %initial modulation phase (phi_m)

Mp_max = 0.54; %max modulation amplitude (M_p)
Mp_min = 0.31; %min modulation amplitude (M_p)

phim_max = 15*pi/180; %max modulation phase (phi_m)
phim_min = -15*pi/180; %min modulation phase (phi_m)

%step parameters used to form the PQ diagram
step_phim_init = 0.5*pi/180; %initial step used to scan different modulation phases
step_phim_fine = 0.1*pi/180; %smaller step used to scan different modulation phases (if constraint is in the 80% range)
step_Mp_init = 0.005; %initial step used to scan different modulation amplitudes
step_Mp_fine = 0.001; %smaller step used to scan different modulation amplitudes (if constraint is in the 80% range)

end_nb = 10; % Minimum of points to enable end criteria verification for PQ diagram generation
%% Calculate data

fcn_step1_PQ_fullbridge_allconstraints_ideal_sw(Vs, Fnom, U_dc, f_switching, Mmod_index, phimod_index, Iac_limit, sim_time, Ts, latest_sim_name,step_init,step_fine,step_phi,end_nb,Il_lim,If_lim,Imos_lim,Iripple_lim,Tj_lim);

%% Extract and plot
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

fcn_step2_PQ_fullbridge(Vs, Fnom, U_dc, f_switching, Mmod_index, phimod_index, Iac_limit, sim_time, Ts, latest_sim_name,Rf,Lf,Il_lim,If_lim,Imos_lim,Iripple_lim,Tj_lim);
