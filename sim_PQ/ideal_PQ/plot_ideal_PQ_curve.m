%% Ideal PQ diagram of the full-bridge converter with an L filter
% Figure 1: effect of the modulation amplitude Mp (circle radius)
% Figure 2: effect of the modulation phase phi_m (position on the circle)
% Figure 3: zoom around (P,Q) = (0,0) with the Mp/phi_m grid in grey and
%           the external and internal constraint borders
clear; close all; clc

%% System parameters (TWIST/SPIN)
Vs  = 12*sqrt(2);   % grid voltage, peak [V] (fcn_mphilines works in rms)
Vdc = 40;           % DC bus voltage [V]
Rf  = 2*(16e-3+20e-3);        % filter resistance [Ohm]
Lf  = 66e-6;        % filter inductance [H]
f   = 50;           % grid frequency [Hz]
omega = 2*pi*f;
Vs_rms = Vs/sqrt(2);

% Circle center (Mp = 0) and radius per unit of Mp
Z2 = Rf^2 + (omega*Lf)^2;
Pc = -Rf*Vs_rms^2/Z2;            % [W]
Qc = -omega*Lf*Vs_rms^2/Z2;      % [var]
R_per_Mp = Vs_rms*(Vdc/sqrt(2))/sqrt(Z2);   % radius for Mp = 1 [VA]
Mp0 = Vs/Vdc;                    % Mp giving (P,Q) = (0,0) with phi_m = 0

%% Constraints
% External
Mp_max   = 1;      % modulation index (full bridge)
Idc_max  = 10;     % DC cable current [A]
Iac_max  = 15;     % AC cable current [A rms]
% Internal
If_max   = 7;      % fuse current [A rms]
IL1_max  = 13;     % L1 current [A rms]
IMOS_max = 40;     % MOSFET current [A rms]
IL_MOS_max = sqrt(2)*IMOS_max;   % I_L at the MOSFET limit: each MOSFET conducts half of the time (I_MOS = I_L/sqrt(2))
TJ_max   = 175 + 273.15;   % MOSFET junction temperature [K]

% Thermal model: T_J = T_A + (R_JC+R_CA)*(P_cond + P_sw), solved for IL_rms
T_A    = 323;      % ambient [K]
R_JC   = 1;        % [K/W]
R_CA   = 74;       % [K/W]
T_rise = 11e-9;    % [s]
T_fall = 6e-9;     % [s]
ron_FET = 0.016;   % [Ohm]
U_dc   = Vdc;
f_switching = 200e3;   % [Hz] (F_SWITCHING in src/main.cpp)
% P_cond = a*I^2, P_sw = b*I  ->  (R_JC+R_CA)*(a*I^2 + b*I) = TJ_max - T_A
a = ron_FET;
b = (U_dc*f_switching*(T_rise+T_fall))/2 * 2/(sqrt(2)*pi);
Rth = R_JC + R_CA;
IT_max = (-b + sqrt(b^2 + 4*a*(TJ_max - T_A)/Rth))/(2*a);   % [A rms]
fprintf('Temperature limit -> IL_rms <= %.2f A (S <= %.0f VA)\n', IT_max, Vs_rms*IT_max);

%% Colours
col_Mp   = @(n) interp1([0 1],[0.62 0.79 0.93; 0.03 0.19 0.42],linspace(0,1,n));  % light -> dark blue
col_grey_minor = [0.85 0.85 0.85];
col_grey_major = [0.60 0.60 0.60];
col_c = struct('fuse',[0.80 0.25 0.20], 'L1',[0.93 0.55 0.10], ...
               'MOS',[0.45 0.25 0.65], 'TJ',[0.10 0.55 0.35]);

phi_fine = linspace(0,2*pi,721);

%% Figure 1 - effect of Mp
Mp_list = 0:0.25:1;                % no overmodulation (Mp <= 1)
phim_marks = (0:30:330)*pi/180;
cols = col_Mp(numel(Mp_list));

figure(1), clf, box on, hold on, grid on
h = gobjects(0); lg = {};
for k = 1:numel(Mp_list)
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_fine,Mp_list(k));
    h(end+1) = plot(P/1e3,Q/1e3,'-','Color',cols(k,:),'LineWidth',1.5); %#ok<SAGROW>
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phim_marks,Mp_list(k));
    plot(P/1e3,Q/1e3,'.','Color',cols(k,:),'MarkerSize',12,'HandleVisibility','off');
    lg{end+1} = sprintf('$M_p = %.2f$',Mp_list(k)); %#ok<SAGROW>
    if Mp_list(k) == Mp_max   % modulation limit drawn on top, in black
        set(h(end),'Color','k','LineStyle','--','LineWidth',1.5);
        lg{end} = '$M_p = 1$ (modulation limit)';
    end
end
[P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_fine,Mp0);
h(end+1) = plot(P/1e3,Q/1e3,':','Color',col_c.fuse,'LineWidth',1.5);
lg{end+1} = sprintf('$M_p = V_s/V_{dc} = %.2f$ (through $(0,0)$)',Mp0);
h(end+1) = plot(Pc/1e3,Qc/1e3,'+k','MarkerSize',12,'LineWidth',2);
lg{end+1} = sprintf('Center $(%.2f, %.2f)$',Pc/1e3,Qc/1e3);
h(end+1) = plot(0,0,'xk','MarkerSize',10,'LineWidth',2); lg{end+1} = '$(P,Q) = (0,0)$';
% Zoom window (Figure 3), adapted to the constraints: it contains the
% largest constraint border (current circles and i_dc lines) with a 10% margin.
% (the Mp = 1 circle is drawn too: it shows only if it falls inside the window)
S_borders = [Vs_rms*[Iac_max If_max IL1_max IL_MOS_max IT_max], Vdc*Idc_max];   % [VA]
zw = ceil(1.1*max(S_borders)/50)*50/1e3;          % rounded up to 50 VA, in kW
fprintf('Zoom window: +-%.2f kW\n', zw);
plot(zw*[-1 1 1 -1 -1],zw*[-1 -1 1 1 -1],'-','Color',col_c.fuse,'LineWidth',1,'HandleVisibility','off');
text(zw,zw,' Fig. zoom','Color',col_c.fuse,'VerticalAlignment','bottom','Interpreter','latex');
axis equal
xlim((Pc + 1.22*Mp_max*R_per_Mp*[-1 1])/1e3), ylim((Qc + 1.22*Mp_max*R_per_Mp*[-1 1])/1e3)
axis square
xlabel('$P$ [kW]','Interpreter','latex'), ylabel('$Q$ [kVar]','Interpreter','latex')
legend(h,lg,'Interpreter','latex','Location','eastoutside')

%% Figure 2 - effect of phi_m
phim_list_deg = 0:30:330;
Mp_ray = linspace(0,max(Mp_list),101);
Mp_ray_marks = Mp_list(Mp_list > 0);   % same Mp values as Figure 1
cols_phi = hsv2rgb([(0:numel(phim_list_deg)-1)'/numel(phim_list_deg), ...
    0.85*ones(numel(phim_list_deg),1), 0.75*ones(numel(phim_list_deg),1)]);   % cyclic, darkened

figure(2), clf, box on, hold on, grid on
for Mp = Mp_ray_marks   % faint reference circles
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_fine,Mp);
    plot(P/1e3,Q/1e3,'-','Color',col_grey_minor,'HandleVisibility','off');
end
h = gobjects(0); lg = {};
for k = 1:numel(phim_list_deg)
    phi = phim_list_deg(k)*pi/180;
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi,Mp_ray);
    h(end+1) = plot(P/1e3,Q/1e3,'-','Color',cols_phi(k,:),'LineWidth',1.5); %#ok<SAGROW>
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi,Mp_ray_marks);
    plot(P/1e3,Q/1e3,'.','Color',cols_phi(k,:),'MarkerSize',12,'HandleVisibility','off');
    % label placed just outside the Mp = 1 circle, on the line's direction
    u = [P(end)-Pc, Q(end)-Qc]; u = u/norm(u);
    r_lab = 1.10*Mp_max*R_per_Mp;
    text((Pc+r_lab*u(1))/1e3,(Qc+r_lab*u(2))/1e3,sprintf('$%d^\\circ$',phim_list_deg(k)), ...
        'Interpreter','latex','Color',cols_phi(k,:)*0.8, ...
        'HorizontalAlignment','center','VerticalAlignment','middle');
    lg{end+1} = sprintf('$\\varphi_m = %d^\\circ$',phim_list_deg(k)); %#ok<SAGROW>
end
[P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_fine,Mp_max);
h(end+1) = plot(P/1e3,Q/1e3,'--k','LineWidth',1.2); lg{end+1} = '$M_p = 1$ (modulation limit)';
h(end+1) = plot(Pc/1e3,Qc/1e3,'+k','MarkerSize',12,'LineWidth',2);
lg{end+1} = sprintf('Center $(%.2f, %.2f)$',Pc/1e3,Qc/1e3);
h(end+1) = plot(0,0,'xk','MarkerSize',10,'LineWidth',2); lg{end+1} = '$(P,Q) = (0,0)$';
axis equal
xlim((Pc + 1.22*Mp_max*R_per_Mp*[-1 1])/1e3), ylim((Qc + 1.22*Mp_max*R_per_Mp*[-1 1])/1e3)
axis square
xlabel('$P$ [kW]','Interpreter','latex'), ylabel('$Q$ [kVar]','Interpreter','latex')
legend(h,lg,'Interpreter','latex','Location','eastoutside','NumColumns',1)

%% Figure 3 - zoom around (0,0) with Mp/phi_m map and constraints
figure(3), clf, box on, hold on
xlim(zw*[-1 1]), ylim(zw*[-1 1]), axis square manual

% --- Grey "cartography" grid: iso-Mp arcs and iso-phi_m lines
% Range of Mp and phi_m needed to cover the window: inverse of the PQ
% equations on the window border,
%   (P-Pc) + j(Q-Qc) = Mp*R_per_Mp * exp(j*(angle(Rf+j*omega*Lf) - phi_m))
t = linspace(-1,1,201)*zw*1e3;
P_edge = [t, zw*1e3*ones(size(t)), fliplr(t), -zw*1e3*ones(size(t))];
Q_edge = [-zw*1e3*ones(size(t)), t, zw*1e3*ones(size(t)), fliplr(t)];
Mp_edge  = hypot(P_edge-Pc, Q_edge-Qc)/R_per_Mp;
phi_edge = angle(Rf+1j*omega*Lf) - angle((P_edge-Pc) + 1j*(Q_edge-Qc));
phi_edge = angle(exp(1j*phi_edge))*180/pi;        % [deg], wrapped to +-180
% grid spacing: ~50 minor lines across the window, major line every 5 minor
nice = [0.001 0.002 0.005 0.01 0.02 0.05 0.1];
dMp = nice(find(nice >= (max(Mp_edge)-min(Mp_edge))/50, 1));
nice_deg = [0.1 0.2 0.5 1 2 5 10];
dph = nice_deg(find(nice_deg >= (max(phi_edge)-min(phi_edge))/50, 1));
Mp_grid   = dMp*(floor(min(Mp_edge)/dMp):ceil(max(Mp_edge)/dMp));
phim_grid = dph*(floor(min(phi_edge)/dph):ceil(max(phi_edge)/dph));   % [deg]
phi_line  = linspace(min(phim_grid)-dph, max(phim_grid)+dph, 1201)*pi/180;
Mp_line   = linspace(max(min(Mp_grid)-dMp,0), max(Mp_grid)+dMp, 451);
for Mp = Mp_grid
    major = abs(mod(round(Mp/dMp),5)) < 1e-9;
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_line,Mp);
    plot(P/1e3,Q/1e3,'-','Color',ifelse(major,col_grey_major,col_grey_minor), ...
        'LineWidth',ifelse(major,0.9,0.5),'HandleVisibility','off');
end
for ph = phim_grid
    major = abs(mod(round(ph/dph),5)) < 1e-9;
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,ph*pi/180,Mp_line);
    plot(P/1e3,Q/1e3,'-','Color',ifelse(major,col_grey_major,col_grey_minor), ...
        'LineWidth',ifelse(major,0.9,0.5),'HandleVisibility','off');
end
% labels of the major grid lines (only those inside the window)
lab = {'Interpreter','latex','Color',col_grey_major*0.8,'FontSize',8, ...
       'HorizontalAlignment','center','BackgroundColor','w','Margin',0.5};
% Mp labels where the major iso-Mp lines cross Q = 0.6*zw (upper part of the window)
for Mp = Mp_grid(abs(mod(round(Mp_grid/dMp),5)) < 1e-9)
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_line,Mp);
    [dmin,i] = min(abs(Q/1e3 - 0.6*zw) + 1e9*(abs(P/1e3) > 0.92*zw));
    if dmin < 0.02*zw, text(P(i)/1e3,Q(i)/1e3,sprintf('$%g$',Mp),lab{:}); end
end
% phi_m labels where the major iso-phi_m lines cross P = 0.75*zw (right part of the window)
for ph = phim_grid(abs(mod(round(phim_grid/dph),5)) < 1e-9)
    [P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,ph*pi/180,Mp_line);
    [dmin,i] = min(abs(P/1e3 - 0.75*zw) + 1e9*(abs(Q/1e3) > 0.92*zw));
    if dmin < 0.02*zw, text(P(i)/1e3,Q(i)/1e3,sprintf('$%g^\\circ$',ph),lab{:}); end
end

% --- Feasible area: intersection of all constraints, traced along rays from (0,0)
I_bind = min([Iac_max If_max IL1_max IL_MOS_max IT_max]);
th = linspace(0,2*pi,1441); r = zeros(size(th));
C = [Pc Qc]; R1 = Mp_max*R_per_Mp;
for k = 1:numel(th)
    u = [cos(th(k)) sin(th(k))];
    r_Mp = u*C' + sqrt((u*C')^2 - C*C' + R1^2);   % ray / Mp = 1 circle
    r_dc = Vdc*Idc_max/max(abs(u(1)),eps);        % ray / idc lines
    r(k) = min([Vs_rms*I_bind, r_dc, r_Mp]);
end
hF = fill(r.*cos(th)/1e3, r.*sin(th)/1e3, [0.75 0.87 0.95], ...
    'EdgeColor','none','FaceAlpha',0.6);
uistack(hF,'bottom');

% --- External constraints
h = gobjects(0); lg = {};
[P,Q] = fcn_mphilines(Vs,Vdc,f,Rf,Lf,phi_fine,Mp_max);
plot(P/1e3,Q/1e3,'-k','LineWidth',1.5,'HandleVisibility','off');   % outside the view, not in legend
h(end+1) = fcn_plot_idclimit(Vdc,Idc_max,'--k','LineWidth',1.2);
lg{end+1} = sprintf('$i_{dc} = %d$ A',Idc_max);
h(end+1) = fcn_plot_ilimit(Vs,Iac_max,':k','LineWidth',1.5);
lg{end+1} = sprintf('$i_{ac} = %d$ A rms',Iac_max);
% --- Internal constraints
h(end+1) = fcn_plot_ilimit(Vs,If_max,'-','Color',col_c.fuse,'LineWidth',1.5);
lg{end+1} = sprintf('$I_f = %d$ A rms',If_max);
h(end+1) = fcn_plot_ilimit(Vs,IL1_max,'-','Color',col_c.L1,'LineWidth',1.5);
lg{end+1} = sprintf('$I_{L_1} = %d$ A rms',IL1_max);
h(end+1) = fcn_plot_ilimit(Vs,IL_MOS_max,'-','Color',col_c.MOS,'LineWidth',1.5);
lg{end+1} = sprintf('$I_{MOS} = %d$ A rms ($I_L = %.1f$ A rms)',IMOS_max,IL_MOS_max);
h(end+1) = fcn_plot_ilimit(Vs,IT_max,'-.','Color',col_c.TJ,'LineWidth',1.5);
lg{end+1} = sprintf('$T_{J,MOS} = 175^\\circ$C ($I_L = %.1f$ A rms)',IT_max);
h(end+1) = hF; lg{end+1} = 'Feasible area';

% --- Reference points
h(end+1) = plot(0,0,'xk','MarkerSize',10,'LineWidth',2);
lg{end+1} = sprintf('$(0,0)$: $M_p = V_s/V_{dc} = %.2f$, $\\varphi_m = 0$',Mp0);
% the circle center is outside the window: arrow pointing towards it
u = C/norm(C); p0 = 0.80*zw*u/max(abs(u)); p1 = 0.97*zw*u/max(abs(u));
quiver(p0(1),p0(2),p1(1)-p0(1),p1(2)-p0(2),0,'k','LineWidth',1.2, ...
    'MaxHeadSize',2,'HandleVisibility','off');
text(p0(1),p0(2),sprintf('  to center $(%.2f, %.2f)$',Pc/1e3,Qc/1e3), ...
    'Interpreter','latex','HorizontalAlignment','left','VerticalAlignment','top', ...
    'FontSize',9,'BackgroundColor','w','Margin',0.5);

xlim(zw*[-1 1]), ylim(zw*[-1 1])
xlabel('$P$ [kW]','Interpreter','latex'), ylabel('$Q$ [kVar]','Interpreter','latex')
legend(h,lg,'Interpreter','latex','Location','eastoutside')
set(gca,'Layer','top')

%% Local helpers
function out = ifelse(c,a,b)
if c, out = a; else, out = b; end
end

function tf = inwin(x,y,w)
tf = abs(x) < w && abs(y) < w;
end

%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% %Following tutorial without modifications
figure_PP(1,'Figures/ideal_Mp.png','width',13.125,'height',9) % Export to .png
figure_PP(2,'Figures/ideal_phim.png','width',13.125,'height',9) % Export to .png
figure_PP(3,'Figures/ideal_zoom.png','width',13.125,'height',9) % Export to .png
