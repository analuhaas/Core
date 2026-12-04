function figureHandle = fcn_plot_scope_vc_regulation(scopeMimicry)
%FCN_PLOT_SCOPE_VC_REGULATION plots the v_c regulation channels of the board ScopeMimicry
%   v_ref (sine) and v_c (Vgrid) with their instantaneous difference, then the
%   values computed by regulate_vc_to_vref() in the dq frame (every 100 us):
%   |V_c| with V_ref, and the errors E_d = V_ref - V_d and E_q = 0 - V_q seen
%   by the d and q PIs.
%
%   scopeMimicry: struct from fcn_scope_mimicry_acquisition (t + one field per channel)

tMs = scopeMimicry.t * 1e3;
Vref = max(abs(scopeMimicry.sine)); % [V peak] amplitude of the teaching sine

figure_name = 'ScopeMimicry v_c regulation';
% Reuse figure if already plotted before
figureHandle = findobj(groot, 'Type', 'figure', 'Name', figure_name);
if isempty(figureHandle)
    figureHandle = figure('Name', figure_name, 'NumberTitle', 'off');
else
    figureHandle = figureHandle(1);
    figure(figureHandle);
    clf(figureHandle);
end

% Instantaneous voltages
subplot(4, 1, 1), hold on, grid on, box on
plot(tMs, scopeMimicry.sine);
plot(tMs, scopeMimicry.Vgrid);
ylabel('Voltage (V)');
legend('v_{ref} (sine)', 'v_c (Vgrid)', 'Location', 'eastoutside');
title('ScopeMimicry v_c regulation');

% Instantaneous regulation error
subplot(4, 1, 2), hold on, grid on, box on
plot(tMs, scopeMimicry.vc_error);
ylabel('Voltage (V)');
legend(sprintf('v_{ref} - v_c (rms %.3f V)', rms(scopeMimicry.vc_error)), 'Location', 'eastoutside');

% Phasor amplitude
subplot(4, 1, 3), hold on, grid on, box on
plot(tMs, scopeMimicry.Vc_amplitude);
yline(Vref, '--');
ylabel('Voltage (V peak)');
legend('|V_c|', 'V_{ref}', 'Location', 'eastoutside');

% d and q errors (inputs of the PIs)
subplot(4, 1, 4), hold on, grid on, box on
plot(tMs, scopeMimicry.E_d);
plot(tMs, scopeMimicry.E_q);
ylabel('Error (V)');
legend(sprintf('E_d = V_{ref} - V_d (mean %+.3f V)', mean(scopeMimicry.E_d)), ...
    sprintf('E_q = 0 - V_q (mean %+.3f V)', mean(scopeMimicry.E_q)), 'Location', 'eastoutside');

xlabel('Time (ms)');
drawnow;

end
