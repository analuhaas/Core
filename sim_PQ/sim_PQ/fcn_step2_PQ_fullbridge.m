function [] = fcn_step2_PQ_fullbridge(save_file)
%FCN_STEP2_PQ_FULLBRIDGE Plots the PQ diagram scanned by step 1
%   Figure 1: zoom around (P,Q) = (0,0), like the ideal_PQ figure: grey
%             lines of the simulated M_p and phi_m, constraint borders and
%             feasible area
%   Figure 2: simulation (normal lines) against the ideal equations of the
%             ideal_PQ folder (dashed lines)
%   Figure 3: rms inductor current of every simulated point

%% Load data
load(save_file); %variables saved by step 1
Ps = P_fft_50Hz;
Qs = Q_fft_50Hz;
Iac_lim = lim.Iac; %ac current limit [A rms] - external, ideal border only (not in the search)
Idc_lim = lim.Idc; %dc current limit [A] - external, ideal border only (not in the search)

addpath(fullfile(fileparts(mfilename('fullpath')),'..','ideal_PQ')) %fcn_mphilines (ideal equations)

Vs_rms = Vs/sqrt(2); %ac source voltage [V rms]
omega = 2*pi*Fnom;
Pc = -Rf*Vs_rms^2/(Rf^2+(omega*Lf)^2); %center of the ideal PQ circle [W]
Qc = -omega*Lf*Vs_rms^2/(Rf^2+(omega*Lf)^2); %center of the ideal PQ circle [var]
Mp0 = Vs/U_dc; %M_p of the (0,0) point

%% Constraint borders from the simulated points
%each constraint is interpolated on a grid of the PQ plane, its border is
%the line where constraints = 0
P_grid = linspace(-600,600,601); %[W]
Q_grid = linspace(-600,600,601); %[var]
[P_mesh, Q_mesh] = meshgrid(P_grid, Q_grid);

nb_constraints = size(constraints,1);
constraints_grid = zeros(length(Q_grid), length(P_grid), nb_constraints);
for i = 1:nb_constraints
    F = scatteredInterpolant(Ps', Qs', constraints(i,:)', 'natural', 'none');
    constraints_grid(:,:,i) = F(P_mesh, Q_mesh);
end

%names, colors and line styles of the constraints (same order as in step 1,
%then the external ac and dc current constraints, plotted with the ideal equations)
names_constraints = {'$I_f = '+string(If_lim)+'$ A rms', '$I_{L_1} = '+string(IL_lim)+'$ A rms', ...
    '$I_{MOS} = '+string(Imos_lim)+'$ A rms', '$T_{J,MOS} = '+string(round(Tj_lim-273.15))+'^\circ$C', ...
    '$i_{ac} = '+string(Iac_lim)+'$ A rms', '$i_{dc} = '+string(Idc_lim)+'$ A'};
color_constraints = {[0.80 0.25 0.20], [0.93 0.55 0.10], [0.45 0.25 0.65], [0.10 0.55 0.35], [0 0 0], [0.55 0.35 0.15]};
style_constraints = {'-', '-', '-', '-.', ':', '--'};

%% Figure 1 - simulated PQ diagram (zoom around (0,0))
figure(1), clf, axis square, hold on, box on

%grey lines: same phi_m (every 1 deg, darker every 5 deg)
phi_list = unique(round(phi_m,6));
for ph = phi_list
    phi_deg = ph*180/pi;
    if(abs(phi_deg - round(phi_deg)) > 1e-3), continue, end %only integer degrees
    idx = find(round(phi_m,6) == ph);
    [~, order] = sort(M(idx));
    if(mod(round(phi_deg),5) == 0)
        plot(Ps(idx(order))/1000, Qs(idx(order))/1000, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.9, 'HandleVisibility', 'off')
        [~, i_lab] = min(abs(M(idx) - (Mp0+Mp_max)/2)); %label at the middle of the line
        if(abs(Ps(idx(i_lab))) < 550 && abs(Qs(idx(i_lab))) < 550) %label only inside the zoom
            text(Ps(idx(i_lab))/1000, Qs(idx(i_lab))/1000, string(round(phi_deg))+'$^\circ$', 'Interpreter', 'latex', ...
                'Color', [0.45 0.45 0.45], 'FontSize', 8, 'BackgroundColor', 'w', 'Margin', 0.5, 'HorizontalAlignment', 'center')
        end
    else
        plot(Ps(idx(order))/1000, Qs(idx(order))/1000, '-', 'Color', [0.85 0.85 0.85], 'LineWidth', 0.5, 'HandleVisibility', 'off')
    end
end

%grey lines: same M_p (every 0.01, darker every 0.05)
for Mp = round(Mp_min,2):0.01:Mp_max
    idx = find(round(M,6) == round(Mp,6));
    if(length(idx) < 2), continue, end
    [~, order] = sort(phi_m(idx));
    if(mod(round(Mp*100),5) == 0)
        plot(Ps(idx(order))/1000, Qs(idx(order))/1000, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.9, 'HandleVisibility', 'off')
        [~, i_lab] = min(abs(phi_m(idx) - phim_min/2)); %label at phi_m = phim_min/2
        if(abs(Ps(idx(i_lab))) < 550 && abs(Qs(idx(i_lab))) < 550) %label only inside the zoom
            text(Ps(idx(i_lab))/1000, Qs(idx(i_lab))/1000, string(sprintf('%.2f',Mp)), 'Interpreter', 'latex', ...
                'Color', [0.45 0.45 0.45], 'FontSize', 8, 'BackgroundColor', 'w', 'Margin', 0.5, 'HorizontalAlignment', 'center')
        end
    else
        plot(Ps(idx(order))/1000, Qs(idx(order))/1000, '-', 'Color', [0.85 0.85 0.85], 'LineWidth', 0.5, 'HandleVisibility', 'off')
    end
end

%feasible area: all simulated constraints < 0 and inside the ideal external
%constraints (closed border around (0,0))
constraints_max = max(constraints_grid, [], 3);
constraints_max = max(constraints_max, sqrt(P_mesh.^2+Q_mesh.^2)/(Vs_rms*Iac_lim) - 1); %ac current (ideal)
constraints_max = max(constraints_max, abs(P_mesh)/(U_dc*Idc_lim) - 1); %dc current (ideal, losses neglected)
C = contourc(P_grid, Q_grid, constraints_max, [0 0]);
i = 1;
while(i < size(C,2))
    n = C(2,i);
    P_border = C(1,i+1:i+n);
    Q_border = C(2,i+1:i+n);
    if(inpolygon(0, 0, P_border, Q_border))
        fill(P_border/1000, Q_border/1000, [0.75 0.87 0.95], 'EdgeColor', 'none', 'FaceAlpha', 0.6, 'DisplayName', 'Feasible area')
    end
    i = i+n+1;
end

%constraint borders (only the ones inside the scanned area)
for i = 1:nb_constraints
    c_i = constraints_grid(:,:,i);
    if(any(c_i(:) > 0) && any(c_i(:) < 0))
        contour(P_mesh/1000, Q_mesh/1000, c_i, [0 0], 'LineColor', color_constraints{i}, ...
            'LineStyle', style_constraints{i}, 'LineWidth', 1.5, 'DisplayName', names_constraints{i})
    end
end

%external constraints (ideal): ac current circle and dc current lines
phi_circle = linspace(0, 2*pi, 721);
% plot(Vs_rms*Iac_lim*cos(phi_circle)/1000, Vs_rms*Iac_lim*sin(phi_circle)/1000, ':k', 'LineWidth', 1.5, 'DisplayName', names_constraints{5})
% plot([1 1]*U_dc*Idc_lim/1000, [-1 1], '--k', 'LineWidth', 1.2, 'DisplayName', names_constraints{6}) %|P| = U_dc*Idc_lim
% plot(-[1 1]*U_dc*Idc_lim/1000, [-1 1], '--k', 'LineWidth', 1.2, 'HandleVisibility', 'off')

plot(0, 0, 'xk', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', '$(0,0)$: $M_p = V_s/V_{dc} = '+string(sprintf('%.2f',Mp0))+'$, $\varphi_m = 0$')

%arrow to the center of the circle (outside of the zoom)
u = [Pc Qc]/norm([Pc Qc]); %direction of the center
p0 = 0.8*0.6*u/max(abs(u)); p1 = 0.97*0.6*u/max(abs(u));
quiver(p0(1), p0(2), p1(1)-p0(1), p1(2)-p0(2), 0, 'k', 'LineWidth', 1.2, 'MaxHeadSize', 2, 'HandleVisibility', 'off')
text(p0(1), p0(2), '  to center $('+string(sprintf('%.2f',Pc/1000))+', '+string(sprintf('%.2f',Qc/1000))+')$', ...
    'Interpreter', 'latex', 'VerticalAlignment', 'top', 'FontSize', 9, 'BackgroundColor', 'w', 'Margin', 0.5)

xlabel('$P_s$ [kW]','interpreter','latex')
ylabel('$Q_s$ [kVAr]','interpreter','latex')
xlim([-0.6, 0.6])
ylim([-0.6, 0.6])
set(gca, 'Layer', 'top')
legend('Interpreter', 'latex', 'Location', 'eastoutside')

%% Figure 2 - simulation (normal lines) vs ideal equations (dashed lines)
figure(2), clf, axis square, hold on, box on

phi_line = linspace(phim_min, phim_max, 301);
M_line = linspace(Mp_min, Mp_max, 301);
Mp_list = ceil(Mp_min/0.05)*0.05:0.05:Mp_max; %same M_p lines, every 0.05
phi_list_deg = ceil(phim_min*180/pi/5)*5:5:phim_max*180/pi; %same phi_m lines, every 5 deg

%--- 1) Simulation (normal lines, plotted first = below)
%same M_p (grey)
for Mp = Mp_list
    idx = find(round(M,6) == round(Mp,6));
    [~, order] = sort(phi_m(idx));
    plot(Ps(idx(order))/1000, Qs(idx(order))/1000, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 1.2, 'HandleVisibility', 'off')
end
%same phi_m (grey)
for phi_deg = phi_list_deg
    idx = find(round(phi_m*180/pi,3) == phi_deg);
    [~, order] = sort(M(idx));
    plot(Ps(idx(order))/1000, Qs(idx(order))/1000, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 1.2, 'HandleVisibility', 'off')
end
%simulated constraint borders
for i = 1:nb_constraints
    c_i = constraints_grid(:,:,i);
    if(any(c_i(:) > 0) && any(c_i(:) < 0))
        contour(P_mesh/1000, Q_mesh/1000, c_i, [0 0], 'LineColor', color_constraints{i}, ...
            'LineStyle', '-', 'LineWidth', 1.5, 'DisplayName', names_constraints{i})
    end
end

%--- 2) Ideal equations (black dashed lines, plotted after = on top)
%same M_p
% for Mp = Mp_list
%     [P_ideal, Q_ideal] = fcn_mphilines(Vs, U_dc, Fnom, Rf, Lf, phi_line, Mp);
%     plot(P_ideal/1000, Q_ideal/1000, '--k', 'LineWidth', 0.9, 'HandleVisibility', 'off')
% end
% %same phi_m
% for phi_deg = phi_list_deg
%     [P_ideal, Q_ideal] = fcn_mphilines(Vs, U_dc, Fnom, Rf, Lf, phi_deg*pi/180, M_line);
%     plot(P_ideal/1000, Q_ideal/1000, '--k', 'LineWidth', 0.9, 'HandleVisibility', 'off')
% end
%ideal constraint borders: rms current I gives a circle of radius Vs_rms*I
IL_TJ = fzero(@(I) fcn_temperature_calc(I,U_dc,f_switching) - Tj_lim, [0 100]); %IL giving T_J = Tj_lim
I_ideal = [If_lim, IL_lim, sqrt(2)*Imos_lim, IL_TJ]; %IL_rms of the borders (I_MOS = I_L/sqrt(2))
for i = 1:4
    plot(Vs_rms*I_ideal(i)*cos(phi_circle)/1000, Vs_rms*I_ideal(i)*sin(phi_circle)/1000, '--k', ...
        'LineWidth', 1.2, 'HandleVisibility', 'off')
end

%--- 3) Labels of the lines (last = always readable)
for Mp = Mp_list
    [P_lab, Q_lab] = fcn_mphilines(Vs, U_dc, Fnom, Rf, Lf, phim_min/2, Mp);
    if(abs(P_lab) < 550 && abs(Q_lab) < 550) %label only inside the zoom
        text(P_lab/1000, Q_lab/1000, string(sprintf('%.2f',Mp)), 'Interpreter', 'latex', 'Color', [0.45 0.45 0.45], ...
            'FontSize', 8, 'BackgroundColor', 'w', 'Margin', 0.5, 'HorizontalAlignment', 'center')
    end
end
for phi_deg = phi_list_deg
    [P_lab, Q_lab] = fcn_mphilines(Vs, U_dc, Fnom, Rf, Lf, phi_deg*pi/180, (Mp0+Mp_max)/2);
    if(abs(P_lab) < 550 && abs(Q_lab) < 550) %label only inside the zoom
        text(P_lab/1000, Q_lab/1000, string(phi_deg)+'$^\circ$', 'Interpreter', 'latex', 'Color', [0.45 0.45 0.45], ...
            'FontSize', 8, 'BackgroundColor', 'w', 'Margin', 0.5, 'HorizontalAlignment', 'center')
    end
end

%legend entries for the line types
plot(NaN, NaN, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 1.2, 'DisplayName', 'Simulation: same $M_p$ / same $\varphi_m$')
plot(NaN, NaN, '--k', 'LineWidth', 1.2, 'DisplayName', 'Ideal equations ($R_f = '+string(Rf*1000)+'$ m$\Omega$)')
plot(0, 0, 'xk', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', '$(P,Q) = (0,0)$')

xlabel('$P_s$ [kW]','interpreter','latex')
ylabel('$Q_s$ [kVAr]','interpreter','latex')
xlim([-0.6, 0.6])
ylim([-0.6, 0.6])
legend('Interpreter', 'latex', 'Location', 'eastoutside')

%% Figure 3 - colormap according to current value
figure(3), clf, axis square, hold on, grid on, box on

scatter(Ps/1000, Qs/1000, 12, rmsIL, 'filled') % color based on rmsIL

xlabel('$P_s$ [kW]','interpreter','latex')
ylabel('$Q_s$ [kVAr]','interpreter','latex')
xlim([-0.6, 0.6])
ylim([-0.6, 0.6])

colormap(parula)
c = colorbar;
c.Label.String = '$I_L$ [A rms]';
c.Label.Interpreter = 'latex';
end
