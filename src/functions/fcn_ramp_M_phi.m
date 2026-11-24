function [Mp, phi_m] = fcn_ramp_M_phi(ts, Mp_start, phi_m_start, Mp_end, phi_m_end, rampMaxStepM, rampMaxStepPhi, rampStepPause_s, T_ramp)
%FCN_RAMP_M_PHI ramps the converter modulation amplitude Mp and phase phi_m
%linearly from (Mp_start, phi_m_start) to (Mp_end, phi_m_end)
%   The number of steps is chosen so that no step changes Mp by more than
%   rampMaxStepM nor phi_m by more than rampMaxStepPhi [rad]. Waits
%   rampStepPause_s after each step. Returns the final (Mp, phi_m) written.
%   T_ramp (optional) [s]: total duration of the ramp. When given, the steps
%   are scheduled from the start of the ramp (step n held until
%   n*T_ramp/numSteps, the ramp ends at T_ramp) instead of using
%   rampStepPause_s, so the ThingSet write time is included in T_ramp.

numSteps = max([ceil(abs(Mp_end - Mp_start) / rampMaxStepM), ceil(abs(phi_m_end - phi_m_start) / rampMaxStepPhi), 1]);

fprintf('Ramp: Mp %.4f -> %.4f, phi_m %+.4f -> %+.4f rad in %d steps\n', ...
    Mp_start, Mp_end, phi_m_start, phi_m_end, numSteps);

rampStart = tic;
for n = 1:numSteps

    Mp = Mp_start + (Mp_end - Mp_start) * n / numSteps;
    phi_m = phi_m_start + (phi_m_end - phi_m_start) * n / numSteps;

    ts.write("Config", struct("wMp", Mp));
    ts.write("Config", struct("wphi_m", phi_m));

    if nargin >= 9
        pause(max(0, n * T_ramp / numSteps - toc(rampStart))); %fixed total duration T_ramp
    else
        pause(rampStepPause_s);
    end

end

if nargin >= 9 && toc(rampStart) > 1.1 * T_ramp
    warning('Ramp took %.2f s instead of T_ramp = %.2f s (too many steps for the ThingSet write time).', toc(rampStart), T_ramp);
end

end
