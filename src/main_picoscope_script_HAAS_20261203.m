%% Supervisor script
%Description to be added

clc,clear all,close all,

addpath("functions\")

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
picoCfg.picoSerialNumbers = {'10133/0147'}; % <-- EDIT to your two units' serials

% Current-clamp probes:
picoCfg.currentProbeChannelList = { ...
    '10133/0147', 2; ... % Channel B (i_dc)
    };
picoCfg.currentProbeVoltsPerAmp = 0.01;    % 10 mV/A
picoCfg.maxExpectedCurrentA = 5;     % size the range for this; today's signal is ~2 A

% These channels are all direct (1:1, no attenuation) voltage inputs.
picoCfg.voltageChannelList = {}; % none on this scope (u_dc goes through the differential probe)
picoCfg.maxExpectedVoltageV = 50;  % peak volts

% Differential voltage probes: 
picoCfg.diffProbeChannelList = { ...
    '10133/0147', 1, 10; ... % Channel A (u_dc), differential probe 1/10
    };
picoCfg.maxExpectedDiffProbeV = 50;  % [V] peak measured voltage (before the probe attenuation)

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

%% PicoScope acquisition, process data

[channelData, numSamples] = fcn_picoscope_acquisition_scopes(ps4000aDeviceObj, numChannels, probeVoltsPerUnit);
fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoCfg.picoSerialNumbers, picoCfg.secondsPerDivision);

%% Disconnect devices

for s = 1:numScopes

    disconnect(ps4000aDeviceObj{s});
    delete(ps4000aDeviceObj{s});

end

%% Stop the equipments

input('Current probes: turn off current probes, press enter to continue... ', 's');
input('Voltage probes: turn off voltage differential probes, press enter to continue... ', 's');

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% figure_PP(1,'fig1.png','width',8.75,'height',6) % Export to .png
