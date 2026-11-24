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
settle_s   = 5;            % wait after writing before capturing

% Equipment limits - shown in the startup checks, set the equipment accordingly
converterSoftwareLimitA = 10; %[A peak] MAX_CURRENT and MAX_CURRENT_OPERATION in main.cpp
dcSupplyLimitA = 9; %[A] DC supply current limit

%  ScopeMimicry parameters (board scope, dumped on the console port)
consolePort    = "";              % board console port, e.g. "COM41" - "" = the board port not used by ThingSet
scopeTs        = 2 * 100e-6;      % [s] ScopeMimicry sample time (SCOPE_DECIMATION * CONTROL_TASK_PERIOD_US in main.cpp)
scopeTimeout_s = 10;              % [s] max time to wait for the capture and for the dump
%% ------------------------------------------------------------------
%  USER SETTINGS FOR PICOSCOPE CONFIGURATION - edit these to match what you need
%  ------------------------------------------------------------------

% Time/div emulation. PicoScope's on-screen grid is 10 horizontal
% divisions, so total capture window = secondsPerDivision * 10.
secondsPerDivision = 0.010;   % 0.010 = 10 ms/div, 0.005 = 5 ms/div, ...
numDivisions       = 10;
samplesPerDivision = 1000;    % resolution you want within each division
Ts = secondsPerDivision/samplesPerDivision;

% Channel settings applied to every enabled channel (edit per-channel
% below if you need different ranges/coupling per input).
channelCoupling      = 1;  % 1 = ps4000aEnuminfo.enPS4000ACoupling.PS4000A_DC
channelRange          = 8;  % 8 = ps4000aEnuminfo.enPS4000ARange.PS4000A_5V
channelAnalogueOffset = 0.0;

% Trigger switch.
useTrigger = false;   % true = arm a simple trigger, false = free-run capture

% Simple trigger settings (only used if useTrigger = true)
triggerChannel   = 0;    % 0 = Channel A
triggerThreshold = 500;  % mV
triggerDirection = 2;    % 2 = ps4000aEnuminfo.enPS4000AThresholdDirection.PS4000A_RISING
triggerAutoMs    = 1000; % force a trigger after this many ms if none occurs

% Serial numbers of the two PicoScope units.
picoSerialNumbers = {'KP306/0011','KP310/0061'}; % <-- EDIT to your two units' serials

% Current-clamp probes:
currentProbeChannelList = { ...
    'KP306/0011', 1; ... % Channel A (i_c_pos)
    'KP310/0061', 2; ... % Channel B (i_dc)
    'KP310/0061', 3; ... % Channel C (i_c_neg)
    };
currentProbeVoltsPerAmp = 0.1;    % 100 mV/A
maxExpectedCurrentA     = 5;     % size the range for this; today's signal is ~2 A

% These channels are all direct (1:1, no attenuation) voltage inputs
% using the same ~20 V peak configuration as channel D on KP306/0011 -
% they only need a bigger electrical range, no scale factor since
% nothing is dividing the voltage down.
voltageChannelList = { ...
    'KP306/0011', 2; ... % Channel B
    'KP306/0011', 3; ... % Channel C
    'KP306/0011', 4; ... % Channel D
    'KP310/0061', 4; ... % Channel D
    };
maxExpectedVoltageV = 20;  % peak volts

% Differential voltage probes: the scope sees the measured voltage divided by
% the probe attenuation. The range is sized for maxExpectedDiffProbeV / attenuation
% and the curves are scaled back to the measured voltage.
% One row per probe: {serial, channel (1-based), attenuation}.
diffProbeChannelList = { ...
    'KP310/0061', 1, 10; ... % Channel A (u_dc), differential probe 1/10
    };
maxExpectedDiffProbeV = 60;  % [V] peak measured voltage (before the probe attenuation)

% DAC output of the SPIN board (input of the power amplifier that generates
% v_s).
dacSerial       = 'KP306/0011';
maxExpectedDacV = 2;   % peak volts (DAC output range 0-2 V)

% PicoScope 1 (KP306/0011):
% i_c_pos = channel A (index 1), v_DAC output = channel B (index 2),
% v_s = channel C (index 3), v_c = channel D (index 4).
idxIcpos = 1;  
idxVdac = 2;
idxVs = 3;
idxVc = 4;
% PicoScope 2 (KP310/0061):
% u_dc = channel A (index 1), i_dc = channel B (index 2),
% i_c_neg = channel C (index 3), v_s = channel D (index 4).
idxUdc = 1;
idxIdc = 2;
idxIcneg = 3;
idxVs2 = 4;

% Channel indices used by fcn_save_PQ_point (PicoScope 1 / PicoScope 2)
chIdx.Icpos = idxIcpos;
chIdx.Vdac = idxVdac;
chIdx.Vs = idxVs;
chIdx.Vc = idxVc;
chIdx.Udc = idxUdc;
chIdx.Idc = idxIdc;
chIdx.Icneg = idxIcneg;
chIdx.Vs2 = idxVs2;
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

if consolePort == ""
    consolePort = setdiff(ThingSetTools.findPorts("2FE3", "", false), ts.Port);
end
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

% Everything fcn_picoscope_setup needs from the USER SETTINGS FOR PICOSCOPE CONFIGURATION
picoCfg.picoSerialNumbers = picoSerialNumbers;
picoCfg.channelCoupling = channelCoupling;
picoCfg.channelRange = channelRange;
picoCfg.channelAnalogueOffset = channelAnalogueOffset;
picoCfg.useTrigger = useTrigger;
picoCfg.triggerChannel = triggerChannel;
picoCfg.triggerThreshold = triggerThreshold;
picoCfg.triggerDirection = triggerDirection;
picoCfg.triggerAutoMs = triggerAutoMs;
picoCfg.secondsPerDivision = secondsPerDivision;
picoCfg.numDivisions = numDivisions;
picoCfg.samplesPerDivision = samplesPerDivision;
picoCfg.currentProbeChannelList = currentProbeChannelList;
picoCfg.currentProbeVoltsPerAmp = currentProbeVoltsPerAmp;
picoCfg.maxExpectedCurrentA = maxExpectedCurrentA;
picoCfg.voltageChannelList = voltageChannelList;
picoCfg.maxExpectedVoltageV = maxExpectedVoltageV;
picoCfg.diffProbeChannelList = diffProbeChannelList;
picoCfg.maxExpectedDiffProbeV = maxExpectedDiffProbeV;
picoCfg.dacSerial = dacSerial;
picoCfg.dacChannel = idxVdac;
picoCfg.maxExpectedDacV = maxExpectedDacV;

[ps4000aDeviceObj, numChannels, channelLetters, timeIntervalNanoSeconds, probeVoltsPerUnit, probeUnit, Ts_Picoscope] = ...
    fcn_picoscope_setup(picoCfg, ps4000aEnuminfo);
numScopes = numel(ps4000aDeviceObj);

%% Start the equipments

input(sprintf('Startup DC supply: check if DC supply limit is at %g A, press enter to continue... ', dcSupplyLimitA), 's');
input('Startup DC supply: turn on DC supply, press enter to continue... ', 's');

%% Converter and PicoScope acquisition, process data - BEFORE V_C=V_REF ALIGNMENT CHECKPOINT

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s);
fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoSerialNumbers, secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);

% Operating point read on the board
Mp = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "before_vcreg");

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
fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoSerialNumbers, secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);
figVcReg = fcn_plot_scope_vc_regulation(scopeMimicry);

% Operating point reached by the regulation, read on the board
Mp = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");
fprintf('Vc regulation: Mp = %.4f, phi_m = %+.4f rad\n', Mp, phi_m);

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "after_vcreg");

%% Command vs(t)=vc(t) (Mp_AC and phi_AC)

%% Converter and PicoScope acquisition, process data - AFTER V_S=V_C ALIGNMENT CHECKPOINT

boardMeas = fcn_converter_acquisition(ts, measurements, MEAS);
[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
% Start of the regulation, captured by the board when it entered VCREGMODE (not re-armed)
scopeMimicry = fcn_scope_mimicry_acquisition(ts, con, scopeTs, scopeTimeout_s, false);
figPico = fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoSerialNumbers, secondsPerDivision);
fcn_plot_scope_mimicry(scopeMimicry);
figVcReg = fcn_plot_scope_vc_regulation(scopeMimicry);

% Operating point reached by the regulation, read on the board
Mp = ts.read("Measurements/rMp_pu");
phi_m = ts.read("Measurements/rPhiM_rad");
Mp_AC = ts.read("Measurements/rMpAC_pu");
phi_AC = ts.read("Measurements/rPhiAC_rad");
fprintf('Vc regulation: Mp = %.4f, phi_m = %+.4f rad\n', Mp, phi_m);

% Calculate active, reactive and DC power and save the PQ point
[Pfft, Qfft, Pdc] = fcn_save_PQ_point(channelData, chIdx, boardMeas, ...
    Mp, phi_m, Mp_AC, phi_AC, Ts, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, "after_vcreg");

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
input('Current probes: turn off current probes, press enter to continue... ', 's');

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% %Following tutorial without modifications
figure_PP(figVcReg,'PQ_points/20261117/vc_regulation_PI_switchopen_Scopemimicry.png','width',13.125,'height',12) % Export to .png
figure_PP(figPico,'PQ_points/20261117/vc_regulation_PI_switchopen_Pico.png','width',13.125,'height',12) % Export to .png