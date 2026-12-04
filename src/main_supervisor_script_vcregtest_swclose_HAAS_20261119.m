%% Supervisor script
%Description to be added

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

%  V_s=V_c alignment parameters (switch OPEN, v_c regulated by the board in VCREGMODE).
%  Proportional correction per iteration, as the first v_c regulation of main.cpp
%  (commit e9c237d "Vc regulation test with proportional gain")
alignGainV      = 40;      % [V peak per unit of Mp_AC] gain DAC -> amplifier -> transformer
                           % (median |v_s|/Mp_AC of the 20261021/22 PQ points, 29-70 V under load)
alignAlpha      = 0.5;     % fraction of the amplitude/phase error corrected per iteration (ALPHA/BETHA)
Mp_AC_max       = 0.95;    % Mp_AC above ~0.96 clips the DAC (0.52 offset) (M_MAX)
alignVmin       = 2;       % [V rms] below this the phase of v_s is not trusted (V_MIN)
alignTolV       = 0.02;   % [V rms] tolerance on |V_c| - |V_s|
alignTolPhi     = 0.0005;  % [rad] tolerance on phase(V_s) - phase(V_c)
alignMaxIter    = 50;
Ncycles = 5; % [-] Number of cycles for ft calculation

%  Ramp parameters of the converter operating point (Mp, phi_m)
rampMaxStepM    = 0.001;          % max change of Mp per step
rampMaxStepPhi  = 0.01;          % [rad] max change of phi_m per step
rampStepPause_s = 0.05;            % wait after each step
T_vcreg = 1/f0;                   % [s] period of the v_c regulation (VC_REG_TS in main.cpp, one grid period)
T_ramp = 50*T_vcreg;              % [s] duration of each ramp of (Mp, phi_m) in the PQ search, slower than the v_c regulation

% Equipment limits - shown in the startup checks
converterSoftwareLimitA = 10; %[A peak] MAX_CURRENT and MAX_CURRENT_OPERATION in main.cpp
dcSupplyLimitA = 9; %[A] DC supply current limit
acSourceLimitA = 9; %[A] AC source (Philibert) current limit
maxCurrentClosingA = 0.1; %[A]Maximum current during switch closing procedure

%  ScopeMimicry parameters (board scope), used for connecting to board and plotting the data
consolePort    = "";              % board console port, e.g. "COM41" - "" = the board port not used by ThingSet
scopeTs        = 4 * 100e-6;      % [s] ScopeMimicry sample time (SCOPE_DECIMATION * CONTROL_TASK_PERIOD_US in main.cpp)
scopeTimeout_s = 30;              % [s] max time to wait for the capture and for the dump
%% ------------------------------------------------------------------
%  USER SETTINGS FOR PICOSCOPE CONFIGURATION - edit these to match what you need
%  ------------------------------------------------------------------

% Time/div emulation. PicoScope's on-screen grid is 10 horizontal
% divisions, so total capture window = secondsPerDivision * 10.
picoCfg.secondsPerDivision = 0.010;   % 0.010 = 10 ms/div, 0.005 = 5 ms/div, ...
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
[Pfft, Qfft, ~, ~, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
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
[Pfft, Qfft, ~, ~, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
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
    if VsRms > alignVmin && VcRms > alignVmin && abs(Error_mag) < alignTolV && abs(Error_phi) < alignTolPhi
        aligned = true;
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

    % Phase: only corrected once v_s is measurable
    if VsRms > alignVmin && VcRms > alignVmin % V_s passed the threshold
        step_phi = alignAlpha * Error_phi;
        phi_AC_cmd = angle(exp(1j * (phi_AC_cmd - step_phi))); % kept in (-pi, pi]
    end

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
[Pfft, Qfft, ~, ~, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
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

%% Command converter to vc regulation mode using vpa voltage parameters (Mp_AC and phi_AC)

ts.write("Config", struct("wmode", 5)); %vc regulation mode by vpa
pause(settle_s); %Allows the converter to regulate its voltage to v_ref before doing the alignement of v_s

% Verifies that the board is still regulating (5 = VCVPAREGMODE, 3 = ERRORMODE)
boardMode = ts.read("Measurements/rMode");
if ~isequal(boardMode, 5)
    error('Vc regulation: board mode is %s instead of 5 (VCVPAREGMODE).', mat2str(boardMode));
end
%% Go to a certain PQ point and measure

% Operating point after the switch closed, read on the board (start and end of the PQ point test)
Mp_init = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");

[Mp, phi_m] = fcn_ramp_M_phi(ts, Mp_init, phi_m, Mp_init+0.07, phi_m, rampMaxStepM, rampMaxStepPhi, rampStepPause_s, T_ramp);

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% New capture (re-armed): steady state of the v_c regulation with v_s aligned
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
figPico = fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);
figVcReg = fcn_plot_scope_vc_regulation(scopeMimicry);

% Operating point read on the board
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");
fprintf('After v_s alignment: Mp = %.4f, phi_m = %+.4f rad, Mp_AC = %.4f, phi_AC = %+.4f rad\n', Mp, phi_m, Mp_AC, phi_AC);

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft, ~, ~, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts_Picoscope, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "after_vsalign");

%% Command converter to aligned PQ point

[Mp, phi_m] = fcn_ramp_M_phi(ts, Mp, phi_m, Mp_init, phi_m, rampMaxStepM, rampMaxStepPhi, rampStepPause_s, T_ramp);

%% Command converter to transition mode

ts.write("Config", struct("wmode", 6)); %transition mode
pause(settle_s); %Allows the converter to transition

% Verifies that the board is in the right mode (6 = VCREGTRANSITIONMODE, 3 = ERRORMODE)
boardMode = ts.read("Measurements/rMode");
if ~isequal(boardMode, 6)
    error('Transition: board mode is %s instead of 6 (VCREGTRANSITIONMODE).', mat2str(boardMode));
end
%% Open the switch gradually through the parallel resistors
% Steps 1: switch open.
% Step 2-7: take out one resistance added in parallel (from short circuit
% towards a open circuit).

if ~aligned
    error('Switch open: v_c and v_s are not aligned - procedure must NOT be started.');
end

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

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% %Following tutorial without modifications
figure_PP(figVcReg,'PQ_points/20261117/vc_regulation_PI_switchopen_Scopemimicry.png','width',13.125,'height',12) % Export to .png
figure_PP(figPico,'PQ_points/20261117/vc_regulation_PI_switchopen_Pico.png','width',13.125,'height',12) % Export to .png