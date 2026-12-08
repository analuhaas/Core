function ok = fcn_set_dead_time(ts, dead_time_ns, dt_comp, timeout_s)
%FCN_SET_DEAD_TIME sets the HRTIM dead time and the dead-time compensation of the
%TWIST/SPIN board over ThingSet, and waits until the board has applied them
%   ok = fcn_set_dead_time(ts, dead_time_ns, dt_comp)
%   ok = fcn_set_dead_time(ts, dead_time_ns, dt_comp, timeout_s)
%
%   dead_time_ns  HRTIM dead time of both legs [ns], 20 to 350 (Config/wDeadTime_ns)
%   dt_comp       dead-time compensation gain: 0 = off, +1 or -1 = full correction (Config/wDtComp)
%   timeout_s     max time to wait for the board to apply the dead time (default 10 s)
%
%   The board applies a new dead time only while the peak of I1 over one grid
%   period is below 1 A (Measurements/rI1Peak_A): call this function at the start
%   point of the PQ search (Mp0, phi_m0) or with the PWM stopped.
%   Returns false (with a warning, no error) if the dead time was not applied in
%   time, so that the supervisor script can still go through the switch opening.
%
%   Note: the UCC21222 gate driver adds its own 200 ns dead time (R207 = 20 kOhm),
%   so the bridge sees max(dead_time_ns, ~200 ns): values below 200 ns change nothing.

if nargin < 4
    timeout_s = 10;
end

ts.write("Config", struct("wDtComp", dt_comp));
ts.write("Config", struct("wDeadTime_ns", dead_time_ns));

t0 = tic;
ok = false;
while toc(t0) < timeout_s
    applied = ts.read("Measurements/rDeadTime_ns");
    if isequal(applied, dead_time_ns)
        ok = true;
        break;
    end
    pause(0.5);
end

if ok
    fprintf('Dead time: %d ns applied (bridge: %d ns with the 200 ns of the gate driver), compensation %+.2f\n', ...
        dead_time_ns, max(dead_time_ns, 200), dt_comp);
else
    I1_peak = ts.read("Measurements/rI1Peak_A");
    warning(['Dead time: %d ns asked, the board still applies %s ns (peak I1 = %.2f A). ' ...
        'The board changes the dead time only below 1 A.'], dead_time_ns, mat2str(applied), I1_peak);
end

end
