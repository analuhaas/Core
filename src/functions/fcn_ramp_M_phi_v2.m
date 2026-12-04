function [Mp, phi_m] = fcn_ramp_M_phi_v2(ts, Mp_start, phi_m_start, Mp_end, phi_m_end, numSteps, T_ramp)
%FCN_RAMP_M_PHI ramps the converter modulation amplitude Mp and phase phi_m
%linearly from (Mp_start, phi_m_start) to (Mp_end, phi_m_end)

fprintf('Ramp: Mp %.4f -> %.4f, phi_m %+.4f -> %+.4f rad in %d steps\n', ...
    Mp_start, Mp_end, phi_m_start, phi_m_end, numSteps);

rampStart = tic;
for n = 1:numSteps

    Mp = Mp_start + (Mp_end - Mp_start) * n / numSteps;
    phi_m = phi_m_start + (phi_m_end - phi_m_start) * n / numSteps;

    ts.write("Config", struct("wMp", Mp));
    ts.write("Config", struct("wphi_m", phi_m));

    pause(T_ramp * n / numSteps); %fixed total duration T_ramp

end

if toc(rampStart) < 0.9 * T_ramp || toc(rampStart) > 1.1 * T_ramp
    warning('Ramp took %.2f s instead of T_ramp = %.2f s.', toc(rampStart), T_ramp);
end

end
