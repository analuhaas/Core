function [figureHandle, h, V_c_h, I_c_h] = fcn_plot_FFT(channelData, chIdx, Ts, f0, hMax)
%FCN_PLOT_FFT plots the RMS value of each harmonic of f0 of v_c and
%   i_c_pos measured on PicoScope 1.
%   Ts   : [s] PicoScope sample time (Ts_Picoscope)
%   f0   : [Hz] fundamental frequency (50 Hz)
%   hMax : optional, highest harmonic order shown (default: highest below Nyquist, 1/(2*Ts))
%   Outputs h (harmonic orders, 0 = DC), V_c_h [Vrms] and I_c_h [Arms].
%
%   Harmonic h sits at FFT bin k = h*f0*N*Ts + 1, exact only if the capture
%   holds an integer number of periods of f0 (otherwise spectral leakage).

% PicoScope 1 (KP306/0011): v_c and i_c_pos come from the same scope
i_c_pos = channelData{1}{chIdx.Icpos}; % [A] AC current, positive conductor
v_c = channelData{1}{chIdx.Vc}; % [V] converter voltage

N = numel(v_c);
numPeriods = f0*N*Ts;    % periods of f0 in the capture = bins between two harmonics
if abs(numPeriods - round(numPeriods)) > 1e-6
    warning('fcn_plot_FFT: capture holds %.3f periods of %g Hz (not an integer): harmonic values are approximate (leakage).', numPeriods, f0);
end
numPeriods = round(numPeriods);

hNyq = floor(1/(2*Ts*f0)); % highest harmonic below Nyquist
if nargin < 5 || isempty(hMax)
    hMax = hNyq;
end
hMax = min(hMax, hNyq);

% One-sided RMS spectrum: DC is the mean, the other bins rms = sqrt(2)*|X|/N
V_c_fft = abs(fft(v_c))/N;
I_c_fft = abs(fft(i_c_pos))/N;

h = (0:hMax).';
k = h*numPeriods + 1;     % FFT bin of each harmonic
V_c_h = V_c_fft(k);
I_c_h = I_c_fft(k);
V_c_h(2:end) = sqrt(2)*V_c_h(2:end);
I_c_h(2:end) = sqrt(2)*I_c_h(2:end);
V_c_h = V_c_h(:);
I_c_h = I_c_h(:);

figure_name = 'FFT of v_c and i_c_pos (PicoScope 1)';

% Reuse figure if already plotted before
figureHandle = findobj(groot, 'Type', 'figure', 'Name', figure_name);
if isempty(figureHandle)
    figureHandle = figure('Name', figure_name, 'NumberTitle', 'off');
else
    figureHandle = figureHandle(1);
    figure(figureHandle);
    clf(figureHandle);
end

ax1 = subplot(2,1,1); box on, grid on, hold on
bar(h, V_c_h); % harmonics of v_c
ylabel('v_c (Vrms)');
hold off

ax2 = subplot(2,1,2); box on, grid on, hold on
bar(h, I_c_h); % harmonics of i_c_pos
ylabel('i_{c,pos} (Arms)');
xlabel(sprintf('Harmonic order (\\times %g Hz)', f0));
hold off

linkaxes([ax1 ax2], 'x');
xlim(ax1, [-0.5 hMax+0.5]);
sgtitle('Harmonics in PicoScope capture');

end
