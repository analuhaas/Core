function [Pfft, Qfft, P_board, Q_board, Pdc, eta, Icpos_rms, TJ, meas, fileName] = fcn_save_PQ_point(channelData, chIdx, boardMeas, Mp, phi_m, Mp_AC, phi_AC, Ts, timeIntervalNanoSeconds, f0, f_switching, scopeMimicry, stage, extraVars)
%FCN_SAVE_PQ_POINT calculates the active and reactive power (FFT method) and
%the DC-side power of the measured PQ point and saves it, one file per
%point named by date and time
%   channelData: curves of both PicoScopes from fcn_picoscope_acquisition_scopes
%   chIdx: channel indices - PicoScope 1: Icpos, Vdac, Vs, Vc
%                            PicoScope 2: Udc, Idc, Icneg, Vs2
%   boardMeas: board measurements from fcn_converter_acquisition
%   Mp, phi_m, Mp_AC, phi_AC: commanded operating point
%   scopeMimicry (optional): board ScopeMimicry capture from
%   fcn_scope_mimicry_acquisition, saved in the same file as one variable
%   per channel, prefixed "sm_" (e.g. sm_Vgrid), with its time vector t_sm
%   stage (optional): text added at the end of the file name and saved as
%   the variable stage, e.g. "before_vcreg" / "after_vcreg"
%   extraVars (optional): struct whose fields are saved as variables in the
%   same file (e.g. the v_c regulation reference and history)

% PicoScope 1 (KP306/0011)
i_c_pos = channelData{1}{chIdx.Icpos}; % [A] AC current, positive conductor
v_dac = channelData{1}{chIdx.Vdac}; % [V] DAC output (AC source reference)
v_s = channelData{1}{chIdx.Vs}; % [V] AC source voltage
v_c = channelData{1}{chIdx.Vc}; % [V] converter voltage

% PicoScope 2 (KP310/0061)
u_dc = channelData{2}{chIdx.Udc}; % [V] DC-side voltage
i_dc = channelData{2}{chIdx.Idc}; % [A] DC-side current
i_c_neg = channelData{2}{chIdx.Icneg}; % [A] AC current, negative conductor
v_s_2 = channelData{2}{chIdx.Vs2}; % [V] AC source voltage (to align both scopes if needed)

% AC power from v_c and i_c_pos (must come from same scope).
% DC power from u_dc and i_dc (must come from same scope).
%% Calculate power data with SOGI method (same as in the board got from scopemimicry)

w0 = 2*pi*f0;
Kr = 500;   % [rad/s] same as Kr in main.cpp
coswt     = 1 - 0.5*(w0*Ts)^2;
inv_sinwt = 1/(w0*Ts);

v_c_alpha = zeros(size(v_c));  v_c_beta = zeros(size(v_c));
num1 = 0;  den0 = 0;  den1 = 0;  den2 = 0;
for n = 1:numel(v_c)
    num0 = Kr*(v_c(n) - den0);                                   % error uses previous alpha
    den0 = Ts*(num0 - coswt*num1) + 2*coswt*den1 - den2;
    v_c_alpha(n) = den0;
    v_c_beta(n)  = -coswt*inv_sinwt*den0 + inv_sinwt*den1;
    num1 = num0;  den2 = den1;  den1 = den0;
end

i_c_pos_alpha = zeros(size(i_c_pos));  i_c_pos_beta = zeros(size(i_c_pos));
num1 = 0;  den0 = 0;  den1 = 0;  den2 = 0;
for n = 1:numel(i_c_pos)
    num0 = Kr*(i_c_pos(n) - den0);                                   % error uses previous alpha
    den0 = Ts*(num0 - coswt*num1) + 2*coswt*den1 - den2;
    i_c_pos_alpha(n) = den0;
    i_c_pos_beta(n)  = -coswt*inv_sinwt*den0 + inv_sinwt*den1;
    num1 = num0;  den2 = den1;  den1 = den0;
end

t = (0:length(v_c)-1).*Ts;
t = t(:);
theta = w0.*t;
cos_theta = cos(theta);
sin_theta = sin(theta);

v_c_d = v_c_alpha .* cos_theta + v_c_beta .* sin_theta;
v_c_q = - v_c_alpha .* sin_theta + v_c_beta .* cos_theta;
i_c_pos_d = i_c_pos_alpha .* cos_theta + i_c_pos_beta .* sin_theta;
i_c_pos_q = - i_c_pos_alpha .* sin_theta + i_c_pos_beta .* cos_theta;

n_per = round(1/(f0*Ts));                 % samples in one period
idx = numel(t) - n_per + 1:numel(t);
v_c_d     = v_c_d(idx);
v_c_q     = v_c_q(idx);
i_c_pos_d = i_c_pos_d(idx);
i_c_pos_q = i_c_pos_q(idx);

Psogi = 0.5*mean(v_c_d.*i_c_pos_d + v_c_q.*i_c_pos_q);
Qsogi = 0.5*mean(v_c_q.*i_c_pos_d - v_c_d.*i_c_pos_q);
%% Calculate power data with artificial single-phase v~ and i~ system method

v_c_hat = imag(hilbert(v_c));
i_c_pos_hat = imag(hilbert(i_c_pos));

Pab = 0.5*mean(v_c .* i_c_pos + v_c_hat .* i_c_pos_hat);
Qab = 0.5*mean(v_c_hat .* i_c_pos - v_c .* i_c_pos_hat);

%% Calculate power data with fft method

Fs = 1/Ts;     % sampling frequency
N = length(v_c);

V = fft(v_c)/N;
I = fft(i_c_pos)/N;

k = round(f0*N/Fs) + 1;   % fundamental freq index

V1 = V(k);
I1 = I(k);

Vrms = abs(V1)*sqrt(2);
Irms = abs(I1)*sqrt(2);

phi = angle(V1) - angle(I1);

Pfft = Vrms*Irms*cos(phi);
Qfft = Vrms*Irms*sin(phi);

%% Calculate power data by traditional formula
rms(v_c);
rms(i_c_pos);
S = rms(v_c) * rms(i_c_pos);
Peq = mean(v_c .* i_c_pos).*ones(length(S),1);
Qeq = sqrt(S.^2 - Peq.^2);

%% Calculate DC-side power

Pdc = mean(u_dc .* i_dc);

%% Calculate Efficiency

if Pdc > 0 && Pfft > 0
    eta = Pfft / Pdc; % inverter mode: DC -> AC
elseif Pdc < 0 && Pfft < 0
    eta = Pdc / Pfft; % rectifier mode: AC -> DC
else
    eta = NaN;
end

Icpos_rms = rms(i_c_pos); % [A rms] PicoScope 1
Icneg_rms = rms(i_c_neg); % [A rms] PicoScope 2
Vs_rms = rms(v_s); % [V rms] PicoScope 1
Vc_rms = rms(v_c); % [V rms] PicoScope 1
Udc_mean = mean(u_dc); % [V] PicoScope 2
Idc_mean = mean(i_dc); % [A] PicoScope 2
T_j_temp1 = boardMeas.Temp1; % [degC] MOSFET temperature, board Temp1
T_j_temp2 = boardMeas.Temp2; % [degC] MOSFET temperature, board Temp2
t_scope1 = (0:numel(v_c) - 1).' * double(timeIntervalNanoSeconds{1}) * 1e-9; % [s] time vector of the PicoScope 1 curves
t_scope2 = (0:numel(u_dc) - 1).' * double(timeIntervalNanoSeconds{2}) * 1e-9; % [s] time vector of the PicoScope 2 curves

% File name: date and time, the converter operating point and the stage if given
% (e.g. PQpoint_20261016_143012_Mp0.5345_phim+0.1500_after_vcreg.mat)
if nargin < 13
    stage = "";
end
fileName = sprintf('PQpoint_%s_Mp%.4f_phim%+.4f', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss')), Mp, phi_m);
if strlength(stage) > 0
    fileName = sprintf('%s_%s', fileName, stage);
end
fileName = [fileName '.mat'];
save(fileName, ...
    'Psogi', 'Qsogi', 'Pfft', 'Qfft', 'Pab', 'Qab', 'Peq', 'Qeq', 'Pdc', 'eta', 'Mp_AC', 'phi_AC', 'Mp', 'phi_m', 'stage', ...
    'Icpos_rms', 'Icneg_rms', 'Vs_rms', 'Vc_rms', 'Udc_mean', 'Idc_mean', 'T_j_temp1', 'T_j_temp2', ...
    't_scope1', 'i_c_pos', 'v_dac', 'v_s', 'v_c', ...
    't_scope2', 'u_dc', 'i_dc', 'i_c_neg', 'v_s_2');

% Extra variables (e.g. v_c regulation reference and history)
if nargin >= 14 && ~isempty(extraVars)
    save(fileName, '-struct', 'extraVars', '-append');
end

% ScopeMimicry: one variable per channel (sm_<channel name>) + time vector
if nargin >= 12 && ~isempty(scopeMimicry)
    sm = struct();
    sm.t_sm = scopeMimicry.t; % [s] ScopeMimicry time vector
    smNames = setdiff(fieldnames(scopeMimicry), {'t'}, 'stable');
    for k = 1:numel(smNames)
        sm.(['sm_' smNames{k}]) = scopeMimicry.(smNames{k});
    end
    save(fileName, '-struct', 'sm', '-append');
end

T1 = T_j_temp1; %[degC] board Temp1 (read by fcn_converter_acquisition)
T2 = T_j_temp2; %[degC] board Temp2
TJ = T1 + 273.15; %MOSFET temperature [K] (board Temp1)

%board active/reactive power
P_board = mean(scopeMimicry.P_board);
Q_board = mean(scopeMimicry.Q_board);

%data of the point for the live panel
meas.channelData = channelData;
meas.scopeMimicry = scopeMimicry;
meas.regCapture = []; %v_c is regulated by the board (no regulation capture from MATLAB)
meas.Mp = Mp;
meas.phi_m = phi_m;
meas.Mp_AC = Mp_AC;
meas.phi_AC = phi_AC;
meas.vcRegulated = true; %updated by the supervisor script from the board mode
meas.P = Pfft;
meas.Q = Qfft;
meas.Pdc = Pdc;
meas.eta = eta;
meas.T1 = T1;
meas.T2 = T2;

fprintf('PQ point saved to %s | P = %.2f W, Q = %.2f VAr, Pdc = %.2f W, eta = %.2f %%\n', fileName, Pfft, Qfft, Pdc, 100*eta);

end
