%% Supervisor script - dead-time test
% Same sequence as main_supervisor_script_HAAS_20261125.m (start-up, v_c regulation,
% v_s alignment, switch closing, VCVPAREGMODE, Jacobian, PQ search, switch opening).
% Only the PQ search changes: the angle lines of theta_list are run once per case of
% deadTimeCases. The dead time is changed over ThingSet at the start point
% (Mp0, phi_m0), where the current is low, so the test runs without reflashing.
% Every PQ search point is saved with dead_time_ns, dt_comp and dt_case.
% Protocol and analysis: DEADTIME_TEST.md (next to this script).
% Needs the firmware of the same commit (Config/wDeadTime_ns, Config/wDtComp).

clc,clear all,close all,

addpath("functions\")
%% ------------------------------------------------------------------
%  USER SETTINGS FOR TEST CONFIGURATION - edit these to match what you need
%  ------------------------------------------------------------------

% Test configuration parameters
f0 = 50;
f_switching = 200e3;

%  V_c=V_ref alignment parameters
settle_s   = 2;            % wait after writing before capturing

%  V_s=V_c alignment parameters
alignGainV      = 40;      % [V peak per unit of Mp_AC] gain DAC -> amplifier -> transformer
                           % (median |v_s|/Mp_AC of the 20261021/22 PQ points, 29-70 V under load)
alignAlpha      = 0.5;     % fraction of the amplitude/phase error corrected per iteration (ALPHA/BETHA)
Mp_AC_max       = 0.95;    % Mp_AC above ~0.96 clips the DAC (0.52 offset) (M_MAX)
alignVmin       = 2;       % [V rms] below this the phase of v_s is not trusted (V_MIN)
alignTolV       = 0.02;   % [V rms] tolerance on |V_c| - |V_s|
alignTolPhi     = 0.0005;  % [rad] tolerance on phase(V_s) - phase(V_c)
alignMaxIter    = 50;
Ncycles = 5; % [-] Number of cycles for ft calculation

% Exploration PQ parameters
theta_list = [0 180];  % dead-time test: one inverter line (P > 0) and one rectifier line (P < 0)
Sstep = 5; % [W]
step_M_jacobian = 0.06;
step_phi_jacobian = 0.09;
step_M_init = step_M_jacobian/3;
step_phi_init = step_phi_jacobian/3;
singular_tol = 1e-6;
step_scale_min = 0;
step_scale_max = 1.5;

% Limits considered in the PQ diagram (measurable ones of the simulation)
If_lim = 4; %low-side fuse current limit [A rms] (rms of i_c_pos)
Il_lim = 13; %low-side inductance current limit [A rms] (rms of i_c_pos)
Tj_lim = 448; %MOSFET temperature limit [K] (board Temp1), shown in the live panel (constraint not used yet)

%  Dead-time test (DEADTIME_TEST.md). The theta_list lines are run once per case.
%  dt_ns: HRTIM dead time [ns], 20 to 350. The UCC21222 gate driver adds its own 200 ns
%  (R207 = 20 kOhm, 160 to 240 ns), so the bridge sees max(dt_ns, ~200 ns):
%  20 and 100 ns must give the same result, the effect starts above ~240 ns.
%  comp: dead-time compensation gain, 0 = off, +1 / -1 = full correction with either sign.
%  sweep: [] = normal case. A list of gains (e.g. 0.1:0.1:1.2) = Test C sweep: the line
%  runs WITHOUT compensation up to compSweepIrms, then the gain is raised in these steps
%  at that point, one saved point per step (DEADTIME_TEST.md, section 4.1).
%  Switching the full compensation on at the start point (case Cp of 2026-12-07) makes
%  the current jump to ~7 A at the first step: do not use comp = +1 with sweep = [].
% deadTimeCases = struct( ...
%     'name',  {'DT20', 'DT100', 'DT250', 'DT300', 'DT350', 'DT20b', 'Cp', 'Cm'}, ...
%     'dt_ns', {20,     100,     250,     300,     350,     20,      20,   20}, ...
%     'comp',  {0,      0,       0,       0,       0,       0,       +1,   -1}, ...
%     'sweep', {[],     [],      [],      [],      [],      [],      [],   []});
% deadTimeCases = struct( ...
%     'name',  {'CpSweep_modified'}, ...
%     'dt_ns', {20}, ...
%     'comp',  {0}, ...
%     'sweep', {0.1:0.1:1.2});
deadTimeCases = struct( ...
    'name',  {'DT20_50V'}, ...
    'dt_ns', {20}, ...
    'comp',  {0}, ...
    'sweep', {[]});
compSweepIrms = 0;    % [A rms] rms of i_c_pos at which the line stops and the gain sweep starts (If_lim = 4)
compSweepIpk  = 9;      % [A] the sweep stops when the peak |I1| of the board (rI1Peak_A) reaches this
deadTimeBoot_ns = 20;   % dead time set back at the end (boot value of main.cpp)

%  Ramp parameters of the converter operating point (Mp, phi_m)
N_ramp = 20;          % Nb of points in ramp
T_ramp = 1;              % [s] duration of each ramp of (Mp, phi_m) in the PQ search, slower than the v_c regulation

% Equipment limits - shown in the startup checks
converterSoftwareLimitA = 10; %[A peak] MAX_CURRENT and MAX_CURRENT_OPERATION in main.cpp
dcSupplyLimitA = 9; %[A] DC supply current limit
acSourceLimitA = 9; %[A] AC source (Philibert) current limit
maxCurrentClosingA = 0.1; %[A]Maximum current during switch closing procedure

%  ScopeMimicry parameters (board scope), used for connecting to board and plotting the data
consolePort    = "";              % board console port, e.g. "COM41" - "" = the board port not used by ThingSet
scopeTs        = 1 * 100e-6;      % [s] ScopeMimicry sample time (SCOPE_DECIMATION * CONTROL_TASK_PERIOD_US in main.cpp)
scopeTimeout_s = 30;              % [s] max time to wait for the capture and for the dump
%% ------------------------------------------------------------------
%  USER SETTINGS FOR PICOSCOPE CONFIGURATION - edit these to match what you need
%  ------------------------------------------------------------------

% Time/div emulation. PicoScope's on-screen grid is 10 horizontal
% divisions, so total capture window = secondsPerDivision * 10.
picoCfg.secondsPerDivision = 0.020;   % 0.010 = 10 ms/div, 0.005 = 5 ms/div, ...
picoCfg.numDivisions = 10;
picoCfg.samplesPerDivision = picoCfg.secondsPerDivision/10e-6;    % maximum resolution within each division (10 us per sample)

% Channel settings applied to every enabled channel (edit per-channel
% below if you need different ranges/coupling per input).
picoCfg.channelCoupling = 1;  % 1 = ps4000aEnuminfo.enPS4000ACoupling.PS4000A_DC
picoCfg.channelRange = 8;  % 8 = ps4000aEnuminfo.enPS4000ARange.PS4000A_5V
picoCfg.channelAnalogueOffset = 0.0;

% Trigger switch.
picoCfg.useTrigger = false;   % true = arm trigger, false = free-run capture

% Simple trigger settings (only used if useTrigger = true)
picoCfg.triggerChannel = 0;    % 0 = Channel A
picoCfg.triggerThreshold = 500;  % mV
picoCfg.triggerDirection = 2;    % 2 = ps4000aEnuminfo.enPS4000AThresholdDirection.PS4000A_RISING
picoCfg.triggerAutoMs = 1000; % force trigger after this many ms

% Serial numbers of the two PicoScope units.
picoCfg.picoSerialNumbers = {'KP306/0011','KP310/0061'}; % <-- EDIT to your two units' serials

% Current-clamp probes:
picoCfg.currentProbeChannelList = { ...
    'KP306/0011', 1; ... % Channel A (i_c_pos)
    'KP310/0061', 2; ... % Channel B (i_dc)
    'KP310/0061', 3; ... % Channel C (i_c_neg)
    };
picoCfg.currentProbeVoltsPerAmp = 0.1;    % 100 mV/A
picoCfg.maxExpectedCurrentA = 5;     % size the range for this; today's signal is ~2 A

% These channels are all direct (1:1, no attenuation) voltage inputs.
picoCfg.voltageChannelList = { ...
    'KP306/0011', 2; ... % Channel B
    'KP306/0011', 3; ... % Channel C
    'KP306/0011', 4; ... % Channel D
    'KP310/0061', 4; ... % Channel D
    };
picoCfg.maxExpectedVoltageV = 20;  % peak volts

% Differential voltage probes: 
picoCfg.diffProbeChannelList = { ...
    'KP310/0061', 1, 10; ... % Channel A (u_dc), differential probe 1/10
    };
picoCfg.maxExpectedDiffProbeV = 60;  % [V] peak measured voltage (before the probe attenuation)

% DAC output of the SPIN board (input of the power amplifier).
picoCfg.dacSerial = 'KP306/0011';
picoCfg.maxExpectedDacV = 2;   % peak volts (DAC output range 0-2 V)

% PicoScope 1 (KP306/0011):
% i_c_pos = channel A (index 1), v_DAC output = channel B (index 2),
% v_s = channel C (index 3), v_c = channel D (index 4).
chIdx.Icpos = 1;
chIdx.Vdac = 2;
chIdx.Vs = 3;
chIdx.Vc = 4;
% PicoScope 2 (KP310/0061):
% u_dc = channel A (index 1), i_dc = channel B (index 2),
% i_c_neg = channel C (index 3), v_s = channel D (index 4).
chIdx.Udc = 1;
chIdx.Idc = 2;
chIdx.Icneg = 3;
chIdx.Vs2 = 4;

picoCfg.dacChannel = chIdx.Vdac;
%% Configuring Thingset communication with TWIST/SPIN board

input(sprintf('Startup converter: check if software limit (MAX_CURRENT in main.cpp) is at %g A, press enter to continue... ', converterSoftwareLimitA), 's');

MEAS = "Measurements";
KNOWN_PORTS = "";

if ~exist("ts", "var") || ~isvalid(ts) || ~ts.isOpen()
    ts = ThingSetTools(KNOWN_PORTS, 115200, 1.0, "2FE3", "", false);
end
ts.discover();

% Auto-build {short_name: full_path} for every measurement, e.g.
% "rV1Low_V" -> name "V1Low" (between the leading "r" and the "_V" unit).
measurements = containers.Map("KeyType", "char", "ValueType", "any");
for name = ts.fetchChildren(MEAS)
    tok = regexp(char(name), "^r(.+)_(\w+)$", "tokens", "once");
    if ~isempty(tok)
        measurements(tok{1}) = char(MEAS + "/" + name);
    end
end

%% Opening the console port of the TWIST/SPIN board (ScopeMimicry dump)
% The board has two USB serial ports: the ThingSet shell
% (used by ts) and the console, where printk writes the ScopeMimicry dump.

consolePort = setdiff(ThingSetTools.findPorts("2FE3", "", false), ts.Port);

if numel(consolePort) ~= 1
    error('Console port not found (candidates: %s) - set consolePort in the user settings.', strjoin(consolePort, ", "));
end

con = serialport(consolePort, 115200, "Timeout", 5);
configureTerminator(con, "LF");
fprintf('Console port (ScopeMimicry): %s | ThingSet port: %s\n', consolePort, ts.Port);

%% Command converter to initial configuration

ts.write("Config", struct("wBlinkPeriod_s",1.0));
ts.write("Config", struct("wmode", 0));
ts.write("Config", struct("wMp", 0.0));
ts.write("Config", struct("wphi_m", 0.0));
ts.write("Config", struct("wMpAC", 0.0));
ts.write("Config", struct("wphi_AC", 0.0));

% Dead-time test: checks that the firmware has the dead-time control (PWM stopped,
% so the board applies it at once)
if ~fcn_set_dead_time(ts, deadTimeBoot_ns, 0)
    error('Dead time: the board does not apply Config/wDeadTime_ns - flash the firmware of this commit.');
end
%% Load PicoScope configuration information and device connection

input('Current probes: turn on current probes, press enter to continue... ', 's');
input('Before PicoScope connection: Check if current probes offset is close to 0 with PicoScope, press enter to continue... ', 's');
input('Before PicoScope connection: Close all PicoScope windows, press enter to continue... ', 's');
input('Voltage probe: turn on voltage probe, press enter to continue... ', 's');

[ps4000aStructs, ps4000aEnuminfo] = ps4000aSetConfig(); % DO NOT EDIT THIS LINE.

%% PicoScope connection, configuration

[ps4000aDeviceObj, numChannels, channelLetters, timeIntervalNanoSeconds, probeVoltsPerUnit, probeUnit, Ts_Picoscope] = ...
    fcn_picoscope_setup(picoCfg, ps4000aEnuminfo);
numScopes = numel(ps4000aDeviceObj);

%% Start the equipments

input(sprintf('Startup DC supply: check if DC supply limit is at %g A, press enter to continue... ', dcSupplyLimitA), 's');
input('Startup DC supply: turn on DC supply, press enter to continue... ', 's');
input(sprintf('Startup AC source: check if Philibert limit is at %g A, press enter to continue... ', acSourceLimitA), 's');
input('Startup AC source: turn on Philibert (check + validate button), press enter to continue... ', 's');

%% Converter and PicoScope acquisition, process data - BEFORE V_C=V_REF ALIGNMENT CHECKPOINT

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);

% Operating point read on the board
Mp = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "before_vcreg");

%% Command converter to vc regulation mode using vm voltage parameters (Mp and phim)

ts.write("Config", struct("wmode", 4)); %vc regulation mode
pause(settle_s); %Allows the converter to regulate its voltage to v_ref before doing the alignement of v_s

% Verifies that the board is still regulating (4 = VCREGMODE, 3 = ERRORMODE)
boardMode = ts.read("Measurements/rMode");
if ~isequal(boardMode, 4)
    ts.write("Config", struct("wmode", 0));
    ts.write("Config", struct("wMp", 0.0));
    error('Vc regulation: board mode is %s instead of 4 (VCREGMODE), converter set back to idle.', mat2str(boardMode));
end
%% Converter and PicoScope acquisition, process data - AFTER V_C=V_REF ALIGNMENT CHECKPOINT

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% Start of the regulation, captured by the board when it entered VCREGMODE (not re-armed)
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s, false);
fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);
figVcReg = fcn_plot_scope_vc_regulation(scopeMimicry);

% Operating point reached by the regulation, read on the board
Mp = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");
fprintf('Vc regulation: Mp = %.4f, phi_m = %+.4f rad\n', Mp, phi_m);

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "after_vcreg");

%% Command vs(t)=vc(t) (Mp_AC and phi_AC)

Mp_AC_cmd = 0.0;
phi_AC_cmd = 0.0;
aligned = false;

for k = 1:alignMaxIter

    % Sets the AC source operating point, then waits for v_s to settle
    ts.write("Config", struct("wMpAC", Mp_AC_cmd));
    ts.write("Config", struct("wphi_AC", phi_AC_cmd));
    pause(settle_s);

    % v_c and v_s on PicoScope 1 only (the other scope is not needed here)
    [channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);

    % Window of time with complete fundamental frequency periods (to avoid
    % spectral leak
    time_Picoscope = (0:double(numSamples{1})-1).' * Ts_Picoscope; % double: numSamples is an integer type (no complex integer arithmetic)
    v_c = channelData{1}{chIdx.Vc};
    v_c = v_c(:); % Correct to column
    v_s = channelData{1}{chIdx.Vs};
    v_s = v_s(:); % Correct to column

    % Ncycles = floor((time_Picoscope(end) - time_Picoscope(1)) * f0);
    N = round(Ncycles / (f0 * Ts_Picoscope));
    v_c = v_c(1:N);
    v_s = v_s(1:N);
    time_Picoscope = time_Picoscope(1:N);

    % Calculate phasors according to fundamental frequency
    e  = exp(-1j*2*pi*f0*(time_Picoscope));
    Vc = 2/N * sum(v_c .* e) / sqrt(2);
    Vs = 2/N * sum(v_s .* e) / sqrt(2);

    VcRms = abs(Vc);
    VsRms = abs(Vs);
    Error_mag = VcRms - VsRms;      % [V rms] > 0 : v_s too small
    Error_phi = angle(Vs / Vc);     % [rad] phi_Vs - phi_Vc, > 0 : v_s leads

    fprintf('Align %2d | Mp_AC %.4f phi_AC %+.4f rad | Vc %6.3f Vs %6.3f V rms | dphi %+7.3f deg | |Vs-Vc| %.3f V\n', ...
        k, Mp_AC_cmd, phi_AC_cmd, VcRms, VsRms, rad2deg(Error_phi), abs(Vs - Vc));

    % Stop criteria on the absolute errors
    if VsRms > alignVmin && VcRms > alignVmin && abs(Error_mag) < alignTolV
        break;
    end

    % Amplitude
    step_M = alignAlpha * Error_mag / alignGainV;
    Mp_AC_cmd = Mp_AC_cmd + step_M;

    if Mp_AC_cmd < 0 % Mp_AC can only be positive
        Mp_AC_cmd = 0;
    elseif Mp_AC_cmd >= Mp_AC_max % Mp_AC is restricted to a max of 0.96
        Mp_AC_cmd = Mp_AC_max;
    end

end

for k = 1:alignMaxIter

    % Sets the AC source operating point, then waits for v_s to settle
    ts.write("Config", struct("wMpAC", Mp_AC_cmd));
    ts.write("Config", struct("wphi_AC", phi_AC_cmd));
    pause(settle_s);

    % v_c and v_s on PicoScope 1 only (the other scope is not needed here)
    [channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);

    % Window of time with complete fundamental frequency periods (to avoid
    % spectral leak
    time_Picoscope = (0:double(numSamples{1})-1).' * Ts_Picoscope; % double: numSamples is an integer type (no complex integer arithmetic)
    v_c = channelData{1}{chIdx.Vc};
    v_c = v_c(:); % Correct to column
    v_s = channelData{1}{chIdx.Vs};
    v_s = v_s(:); % Correct to column

    % Ncycles = floor((time_Picoscope(end) - time_Picoscope(1)) * f0);
    N = round(Ncycles / (f0 * Ts_Picoscope));
    v_c = v_c(1:N);
    v_s = v_s(1:N);
    time_Picoscope = time_Picoscope(1:N);

    % Calculate phasors according to fundamental frequency
    e  = exp(-1j*2*pi*f0*(time_Picoscope));
    Vc = 2/N * sum(v_c .* e) / sqrt(2);
    Vs = 2/N * sum(v_s .* e) / sqrt(2);

    VcRms = abs(Vc);
    VsRms = abs(Vs);
    Error_mag = VcRms - VsRms;      % [V rms] > 0 : v_s too small
    Error_phi = angle(Vs / Vc);     % [rad] phi_Vs - phi_Vc, > 0 : v_s leads

    fprintf('Align %2d | Mp_AC %.4f phi_AC %+.4f rad | Vc %6.3f Vs %6.3f V rms | dphi %+7.3f deg | |Vs-Vc| %.3f V\n', ...
        k, Mp_AC_cmd, phi_AC_cmd, VcRms, VsRms, rad2deg(Error_phi), abs(Vs - Vc));

    % Stop criteria on the absolute errors
    if abs(Error_phi) < alignTolPhi
        aligned = true;
        break;
    end

    % Phase: only corrected once v_s amplitude is stable
    step_phi = alignAlpha * Error_phi;
    phi_AC_cmd = angle(exp(1j * (phi_AC_cmd - step_phi))); % kept in (-pi, pi]

end

if aligned
    fprintf('V_s alignment: ALIGNED after %d iterations: Mp_AC = %.4f, phi_AC = %+.4f rad\n', k, Mp_AC_cmd, phi_AC_cmd);
    input('Sync: start procedure to close the switch, press enter to continue... ', 's');
else
    warning('V_s alignment: NOT aligned after %d iterations - do NOT close the switch.', alignMaxIter);
end
%% Converter and PicoScope acquisition, process data - AFTER V_S=V_C ALIGNMENT CHECKPOINT

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% New capture (re-armed): steady state of the v_c regulation with v_s aligned
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
figPico = fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);
figVcReg = fcn_plot_scope_vc_regulation(scopeMimicry);

% Operating point read on the board
Mp = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");
fprintf('After v_s alignment: Mp = %.4f, phi_m = %+.4f rad, Mp_AC = %.4f, phi_AC = %+.4f rad\n', Mp, phi_m, Mp_AC, phi_AC);

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "after_vsalign");

%% Command converter to transition mode

ts.write("Config", struct("wmode", 6)); %transition mode
pause(settle_s); %Allows the converter to transition

% Verifies that the board is in the right mode (6 = VCREGTRANSITIONMODE, 3 = ERRORMODE)
boardMode = ts.read("Measurements/rMode");
if ~isequal(boardMode, 6)
    error('Transition: board mode is %s instead of 6 (VCREGTRANSITIONMODE).', mat2str(boardMode));
end
%% Close the switch gradually through the parallel resistors
% Steps 1-6: one resistance added in parallel (from open circuit
% towards a small resistance).
% Step 7: switch closed. After each manual
% action, the rms currents on channels A and B are measured and printed.

if ~aligned
    error('Switch closing: v_c and v_s are not aligned - procedure not started.');
end

numResistorSteps = 6;

for step = 1:numResistorSteps + 1

    if step <= numResistorSteps
        input(sprintf('Switch closing %d/%d: add parallel resistance %d, press enter to continue... ', ...
            step, numResistorSteps + 1, step), 's');
    else
        input(sprintf('Switch closing %d/%d: close the switch, press enter to continue... ', ...
            step, numResistorSteps + 1), 's');
    end

    [numSamples{1}, ~, channelData{1}, ~] = picoscope_acquisition(ps4000aDeviceObj{1}, numChannels{1});
    IaRms = rms(channelData{1}{chIdx.Icpos} / probeVoltsPerUnit{1}(chIdx.Icpos));

    fprintf('Switch closing %d/%d | I_A (ch A) = %.3f A rms\n', ...
        step, numResistorSteps + 1, IaRms);

    if IaRms > maxCurrentClosingA
        warning('Switch closing: current above %.1f A rms (max current for switch manipulation exceeded).', ...
            maxCurrentClosingA);
    end

end

%% Converter and PicoScope acquisition, process data - AFTER SWITCH CLOSED CHECKPOINT

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% New capture (re-armed): steady state of the v_c regulation with v_s aligned
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
figPico = fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);
figVcReg = fcn_plot_scope_vc_regulation(scopeMimicry);

% Operating point read on the board
Mp0 = ts.read("Measurements/rMp_pu");
phi_m0 = ts.read("Measurements/rPhiM_rad");
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");
fprintf('After switch closed: Mp = %.4f, phi_m = %+.4f rad, Mp_AC = %.4f, phi_AC = %+.4f rad\n', Mp0, phi_m0, Mp_AC, phi_AC);

% Calculate active, reactive and DC power and save the PQ point
[P0, Q0] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp0, phi_m0, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "after_switchclosed");

%% Command converter to vc regulation mode using vpa voltage parameters (Mp_AC and phi_AC)

ts.write("Config", struct("wmode", 5)); %vc regulation mode by vpa
pause(settle_s); %Allows the converter to regulate its voltage to v_ref before doing the alignement of v_s

% Verifies that the board is still regulating (5 = VCVPAREGMODE, 3 = ERRORMODE)
boardMode = ts.read("Measurements/rMode");
if ~isequal(boardMode, 5)
    error('Vc regulation: board mode is %s instead of 5 (VCVPAREGMODE).', mat2str(boardMode));
end
%% Do the PQ search

% Initializations of variables
k = 0;
Pref = 0;
Qref = 0;
Plast = P0;
Qlast = Q0;
Mplast = Mp0;
phi_mlast = phi_m0;
scale = 1;
P_M_jacobian = [];
Q_M_jacobian = [];
M_jacobian = [];
P_phim_jacobian = [];
Q_phim_jacobian = [];
phim_jacobian = [];

step_reduced_one = false;
black_point = false;
board_error = false; %true when the board went to ERRORMODE during the PQ search
numPointsLine = 0;
Sstep_original = Sstep;

% Initialize the live panel (one maximized window updated after each point, fcn_plot_live_panel)
figPanel = figure('Name', 'PQ exploration - live panel', 'NumberTitle', 'off', 'Color', 'w', 'WindowState', 'maximized');
panelCfg.chIdx = chIdx;
panelCfg.timeIntervalNanoSeconds = timeIntervalNanoSeconds;
panelCfg.syncCapture = []; %v_c regulated by the board: no MATLAB alignment capture
panelCfg.f0 = f0;
panelCfg.Tj_lim = Tj_lim;
hist.P0 = P0; %aligned point (switch closed checkpoint)
hist.Q0 = Q0;
hist.P = []; hist.Q = []; hist.P_board = []; hist.Q_board = [];
hist.cls = []; hist.T1 = []; hist.T2 = []; hist.vcRegulated = true(1, 0);

% Step 1: Calculate the Jacobian apllying a pure Mp and phi_m step

[Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mp0, phi_m0, Mp0+step_M_jacobian, phi_m0, ...
    N_ramp, T_ramp);

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% New capture (re-armed): steady state of the v_c regulation with v_s aligned
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);

% Operating point read on the board
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "JacobianM");

P_M_jacobian = [P_M_jacobian Pfft];
Q_M_jacobian = [Q_M_jacobian Qfft];
M_jacobian = [M_jacobian Mp];

% Ramp back to initial point (P,Q) = 0
[Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mp, phi_m, Mp0, phi_m0, ...
    N_ramp, T_ramp);

[Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mp0, phi_m0, Mp0, phi_m0+step_phi_jacobian, ...
    N_ramp, T_ramp);

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% New capture (re-armed): steady state of the v_c regulation with v_s aligned
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);

% Operating point read on the board
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft, ~, ~, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "Jacobianphim");

P_phim_jacobian = [P_phim_jacobian Pfft];
Q_phim_jacobian = [Q_phim_jacobian Qfft];
phim_jacobian = [phim_jacobian phi_m];

[Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mp, phi_m, Mp0, phi_m0, ...
    N_ramp, T_ramp);

% Direction calculation with these points using jacobian

A = [P_M_jacobian-P0, P_phim_jacobian-P0; Q_M_jacobian-Q0, Q_phim_jacobian-Q0];

if(abs(det(A)) < singular_tol)
    warning('PQ search: pure-M and pure-phi steps produce nearly parallel PQ directions at (M=%g,phi=%g), increase step_M_jacobian/step_phi_jacobian.', Mp0, phi_m0)
end

dt_error = false; %true when a dead time could not be applied (current not low enough)

for c = 1:numel(deadTimeCases)

    dtCase = deadTimeCases(c);
    fprintf('\n=== Dead-time test, case %d/%d: %s (dead time %d ns, compensation %+.2f)\n', ...
        c, numel(deadTimeCases), dtCase.name, dtCase.dt_ns, dtCase.comp);

    % At the start point (Mp0, phi_m0): the current is low, the board applies the dead time
    if ~fcn_set_dead_time(ts, dtCase.dt_ns, dtCase.comp)
        dt_error = true;
        break;
    end
    pause(settle_s); %v_c regulation settles with the new dead time
    dtVars = struct('dead_time_ns', dtCase.dt_ns, 'dt_comp', dtCase.comp, 'dt_case', dtCase.name);

for theta = theta_list

    dtVars.dt_theta = theta; %angle line, saved with the point
    sweepNow = false; %true when the line stops at compSweepIrms for the Test C sweep

    % Step 2: Calculate Pstep and Qstep, P* and Q* according to Sstep and theta

    theta_rad = deg2rad(theta);
    Pstep = Sstep*cos(theta_rad);
    Qstep = Sstep*sin(theta_rad);

    % Step 3: Calculate corresponding Mp and phim step

    % Direction definition: solve the Jacobian for this angle's direction
    d = [cos(theta_rad); sin(theta_rad)]; %desired unit direction in the PQ plane
    u = A\d; %u = [u_M; u_phi], direction in units of (step_M_init, step_phi_init)
    u = u/norm(u); %unit-normalize so neither component is pinned/divided-by -> avoids blow-up when one axis barely contributes
    step_M_PQsearch = step_M_init * u(1);
    step_phim_PQsearch = step_phi_init * u(2);

    %black x point - at least one constraint is activated, setting the PQ diagram limit
    while(~black_point && ~board_error)

        k = k+1; %update counter
        numPointsLine = numPointsLine+1;

        Pref = Pref + Pstep;
        Qref = Qref + Qstep;

        Mp = Mplast + step_M_PQsearch;
        phi_m = phi_mlast + step_phim_PQsearch;

        [Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mplast, phi_mlast, Mp, phi_m, ...
        N_ramp, T_ramp);

        % Step 4: Measure PQ point

        boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
        [channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
        % New capture (re-armed): steady state of the v_c regulation with v_s aligned
        scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
        fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
        fcn_plot_scope_mimicry(scopeMimicry);
        fcn_plot_scope_vc_regulation(scopeMimicry);
        figFFT = fcn_plot_FFT(channelData, chIdx, Ts_Picoscope, f0, 50); % harmonics 0..50 (up to 2.5 kHz)
        
        % Operating point read on the board
        Mp_AC = ts.read("Measurements/rMpAC_pu");
        phi_AC = ts.read("Measurements/rPhiAC_rad");
        fprintf('PQ search: Mp = %.4f, phi_m = %+.4f rad, Mp_AC = %.4f, phi_AC = %+.4f rad\n', Mp, phi_m, Mp_AC, phi_AC);

        % Verifies that the board did not go to error mode (3 = ERRORMODE)
        boardMode = ts.read("Measurements/rMode");
        if isequal(boardMode, 3)
            board_error = true;
            board_error_msg = sprintf('PQ search: board in ERRORMODE at angle line %g deg, point %d (point %d in total), Mp = %.4f, phi_m = %+.4f rad - PQ search stopped, PWM stopped by the board.', ...
                theta, numPointsLine, k, Mp, phi_m);
            break;
        end

        % Calculate active, reactive and DC power and save the PQ point
        [Pfft, Qfft, P_board, Q_board, Pdc, eta, Icpos_rms, Tj, meas] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
            Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, ...
            "DTtest_" + dtCase.name, dtVars);
        
        rmsIL(k) = Icpos_rms;
        TJ(k) = Tj;
        Pmeas(k) = Pfft;
        Qmeas(k) = Qfft;

        constraints(1,k) = (rmsIL(k)-If_lim)/If_lim; %fuse current constraint
        constraints(2,k) = (rmsIL(k)-Il_lim)/Il_lim; %inductance current constraint
        % constraints(3,k) = (TJ(k)-Tj_lim)/Tj_lim; %mosfet temperature constraint

        % Step 5: Verifies if we are close to constraints
        % black x point - at least one constraint is activated, setting the PQ diagram limit
        % red point - we are in the 80% to 100% zone of at least one constraint, finer sSstep is required
        % grey point - we are below the 80% to 100% zone of all constraints, not much detail is needed so big Sstep is ok
        if(any(constraints(:,k)>=0)) %black x point - at least one constraint is activated, setting the PQ diagram limit
            index_over = find(constraints(:,k)>=0);  %finds indexes of the constraints that were activated
            point_class(k) = 2;
            black_point = true;

        elseif(any(constraints(:,k)>= -0.2)) %red point - we are in the 80% to 100% zone of at least one constraint, finer step_M is required
            if(~step_reduced_one)
                Sstep = Sstep/2;
                Pstep = Sstep*cos(theta_rad);
                Qstep = Sstep*sin(theta_rad);
                step_reduced_one = true;
            end
            point_class(k) = 1;

        else %grey point - we are below the 80% to 100% zone of all constraints, not much detail is needed so big step_M can be used
            point_class(k) = 0;
        end
        % Test C sweep case: the line stops at compSweepIrms, the gain sweep runs at this point
        % if ~isempty(dtCase.sweep) && ~black_point && Icpos_rms >= compSweepIrms
        %     black_point = true;
        %     sweepNow = true;
        % end
        
        % Live plot update
        meas.vcRegulated = isequal(boardMode, 5); %board still regulating v_c (5 = VCVPAREGMODE)
        hist.P = Pmeas; hist.Q = Qmeas;
        hist.P_board(k) = P_board; hist.Q_board(k) = Q_board;
        hist.cls = point_class;
        hist.T1(k) = meas.T1; hist.T2(k) = meas.T2;
        hist.vcRegulated(k) = meas.vcRegulated;
        panelCfg.label = sprintf('Dead-time test %s (%d ns, comp %+.2f) | angle line %g deg, point %d (point %d in total)', ...
            dtCase.name, dtCase.dt_ns, dtCase.comp, theta, numPointsLine, k);
        fcn_plot_live_panel(figPanel, meas, hist, panelCfg);

        % Step 6: Direction correction in amplitude and theta

        Smeas(k) = sqrt(Pmeas(k)^2 + Qmeas(k)^2);
        delta_Smeas(k) = norm([Pmeas(k) - Plast; Qmeas(k) - Qlast]);
        
        %Rescaled in amplitude so that the next point is Sstep
        if(delta_Smeas(k) > Sstep)
            scale = scale * Sstep/delta_Smeas(k);
            if(scale < step_scale_min)
                scale = step_scale_min;
            elseif(scale > step_scale_max)
                scale = step_scale_max;
            end
        end

        % %Rescaled in angle so that the next point is in right direction
        % d_meas = [Pmeas(k); Qmeas(k)];
        % d_meas = d_meas/norm(d_meas);
        % 
        % d_diff = d - d_meas;
        % d_r = d + d_diff;
        % u_r = A\d_r; %u = [u_M; u_phi], direction in units of (step_M_init, step_phi_init)
        % u_r = u_r/norm(u_r); %unit-normalize so neither component is pinned/divided-by -> avoids blow-up when one axis barely contributes
        % step_M_PQsearch = step_M_jacobian * u_r(1) * scale;
        % step_phim_PQsearch = step_phi_jacobian * u_r(2) * scale;
        step_M_PQsearch = step_M_init * u(1) * scale;
        step_phim_PQsearch = step_phi_init * u(2) * scale;

        % Update last measurements to actual measurements
        Plast = Pmeas(k);
        Qlast = Qmeas(k);
        Mplast = Mp;
        phi_mlast = phi_m;
    end

    % Test C sweep: (Mp, phi_m) stay at the last point of the line, the compensation gain
    % goes up in the steps of dtCase.sweep, one saved point per step. It stops at If_lim
    % (rms of i_c_pos), at compSweepIpk (peak |I1| of the board) or in ERRORMODE.
    if sweepNow && ~board_error
        gainApplied = 0;
        for g = dtCase.sweep
            ts.write("Config", struct("wDtComp", g));
            pause(settle_s); %v_c regulation and current settle with the new gain
            gainApplied = g;

            boardMode = ts.read("Measurements/rMode");
            if isequal(boardMode, 3)
                board_error = true;
                board_error_msg = sprintf('Test C sweep: board in ERRORMODE at gain %.2f, angle line %g deg, Mp = %.4f, phi_m = %+.4f rad - PWM stopped by the board.', ...
                    g, theta, Mp, phi_m);
                break;
            end

            boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
            [channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
            scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
            fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
            Mp_AC = ts.read("Measurements/rMpAC_pu");
            phi_AC = ts.read("Measurements/rPhiAC_rad");

            dtVarsSweep = dtVars;
            dtVarsSweep.dt_comp = g; %gain applied for this point
            [~, ~, ~, ~, ~, ~, IcposSweep_rms] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
                Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, ...
                "DTtest_" + dtCase.name, dtVarsSweep);
            I1peakSweep = ts.read("Measurements/rI1Peak_A");
            fprintf('Test C sweep: gain %+.2f, i_c_pos %.2f A rms, peak |I1| %.2f A\n', g, IcposSweep_rms, I1peakSweep);

            if IcposSweep_rms >= If_lim || I1peakSweep >= compSweepIpk
                fprintf('Test C sweep: limit reached at gain %+.2f, sweep stopped.\n', g);
                break;
            end
        end

        % Gain back to 0 in the same steps, before the ramp back to the start point
        if ~board_error
            for g = fliplr(dtCase.sweep(abs(dtCase.sweep) < abs(gainApplied)))
                ts.write("Config", struct("wDtComp", g));
                pause(0.5);
            end
            ts.write("Config", struct("wDtComp", 0));
            pause(settle_s);
        end
    end

    if board_error %board in ERRORMODE: no ramp back
        break;
    end

    [Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mplast, phi_mlast, Mp0, phi_m0, ...
        N_ramp, T_ramp);
    black_point = false;
    step_reduced_one = false;
    Sstep = Sstep_original;
    numPointsLine = 0;
    Mplast = Mp0;
    phi_mlast = phi_m0;
    Pref = 0;
    Qref = 0;
    Plast = P0;
    Qlast = Q0;
    scale = 1;
end

    if board_error %board in ERRORMODE: no other case
        break;
    end

end %dead-time cases

% Dead time and compensation back to the boot values (at the start point, or PWM
% stopped by ERRORMODE: the current is low in both cases)
if ~fcn_set_dead_time(ts, deadTimeBoot_ns, 0)
    warning('Dead time not set back to %d ns: write Config/wDeadTime_ns = %d by hand once the current is low.', ...
        deadTimeBoot_ns, deadTimeBoot_ns);
end

if dt_error %continues to the switch opening procedure
    warning('Dead-time test stopped at case %s: the dead time was not applied (current not low at the start point). Go through the switch opening steps.', ...
        dtCase.name);
end

if board_error %continues to the switch opening procedure
    warning('%s Go through the switch opening steps.', board_error_msg);
end

%% Command converter to transition mode
% Skipped if the board is in ERRORMODE: it ignores the mode request (no regulation running anyway)

if ~board_error
    ts.write("Config", struct("wmode", 6)); %transition mode
    pause(settle_s); %Allows the converter to transition

    % Verifies that the board is in the right mode (6 = VCREGTRANSITIONMODE, 3 = ERRORMODE)
    boardMode = ts.read("Measurements/rMode");
    if ~isequal(boardMode, 6)
        error('Transition: board mode is %s instead of 6 (VCREGTRANSITIONMODE).', mat2str(boardMode));
    end
end

%% Open the switch gradually through the parallel resistors
% Steps 1: switch open.
% Step 2-7: take out one resistance added in parallel (from short circuit
% towards a open circuit).

numResistorSteps = 6;

for step = 1:numResistorSteps + 1

    if step > 1
        input(sprintf('Switch opening %d/%d: take out parallel resistance %d, press enter to continue... ', ...
            step, numResistorSteps + 1, step), 's');
    else
        input(sprintf('Switch opening %d/%d: open the switch, press enter to continue... ', ...
            step, numResistorSteps + 1), 's');
    end

    [numSamples{1}, ~, channelData{1}, ~] = picoscope_acquisition(ps4000aDeviceObj{1}, numChannels{1});
    IaRms = rms(channelData{1}{chIdx.Icpos} / probeVoltsPerUnit{1}(chIdx.Icpos));

    fprintf('Switch opening %d/%d | I_A (ch A) = %.3f A rms\n', ...
        step, numResistorSteps + 1, IaRms);

    if IaRms > maxCurrentClosingA
        warning('Switch opening: current above %.1f A rms (max current for switch manipulation exceeded).', ...
            maxCurrentClosingA);
    end

end
%% Command converter and AC source back to initial configuration

ts.write("Config", struct("wBlinkPeriod_s",1.0));
ts.write("Config", struct("wmode", 0));
ts.write("Config", struct("wMp", 0.0));
ts.write("Config", struct("wphi_m", 0.0));
ts.write("Config", struct("wMpAC", 0.0));
ts.write("Config", struct("wphi_AC", 0.0));

pause(settle_s);
ts.write("Config", struct("wmode", 0));
%% Disconnect devices

for s = 1:numScopes

    disconnect(ps4000aDeviceObj{s});
    delete(ps4000aDeviceObj{s});

end
%% close connection
ts.close();
delete(con); % console port (ScopeMimicry)

%% Stop the equipments

input('DC supply: turn off DC supply, press enter to continue... ', 's');
input('AC source: turn off Philibert (uncheck + validate button), press enter to continue... ', 's');
input('Current probes: turn off current probes, press enter to continue... ', 's');
input('Voltage probes: turn off voltage differential probes, press enter to continue... ', 's');

%% Dead-time test analysis (DEADTIME_TEST.md)
% The points are saved in the current folder: the analysis keeps the DTtest files only
R_deadtime = fcn_analyse_deadtime_test(pwd);

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% figure_PP(figVcReg,'PQ_points/20261120/vc_regulation_PI_switchopen_Scopemimicry.png','width',13.125,'height',12) % Export to .png
% figure_PP(figPico,'PQ_points/20261120/vc_regulation_PI_switchopen_Pico.png','width',13.125,'height',12) % Export to .png