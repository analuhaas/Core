%% Plot vc=vs=vref regulation result with switch open

% Plot vc(t)=vref(t) regulation of scopemimicry
load("PQpoint_20261124_154753_Mp0.4311_phim+0.0023_after_vcreg.mat");
Vref = 12*sqrt(2);

figure(1), hold on
subplot(3,2,1), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,3), box on, grid on, hold on   
    plot(t_sm,Vref-sm_E_d)
    plot(t_sm,-sm_E_q)
    plot(t_sm,Vref.*ones(length(t_sm),1), '--k') 
    plot(t_sm,zeros(length(t_sm),1),'--k')
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$V_{d}$','$V_{q}$','$V_{ref,d}$','$V_{ref,q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,5), box on, grid on, hold on
    plot(t_sm,sm_E_d)
    plot(t_sm,sm_E_q)
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Error [V]','Interpreter','latex')
legend('$E_{d}$','$E_{q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,2), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,4), box on, grid on, hold on   
    plot(t_sm,Vref-sm_E_d)
    plot(t_sm,-sm_E_q)
    plot(t_sm,Vref.*ones(length(t_sm),1), '--k') 
    plot(t_sm,zeros(length(t_sm),1),'--k')
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$V_{d}$','$V_{q}$','$V_{ref,d}$','$V_{ref,q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,6), box on, grid on, hold on
    plot(t_sm,sm_E_d)
    plot(t_sm,sm_E_q)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Error [V]','Interpreter','latex')
legend('$E_{d}$','$E_{q}$','Interpreter','latex'), legend boxon % R2018b and later

% Plot vs(t)=vc(t) regulation of PicoScope
load("PQpoint_20261124_154920_Mp0.4300_phim-0.0008_after_vsalign.mat");

figure(2), hold on
subplot(2,1,1), box on, grid on, hold on
    plot(t_scope1,v_s)
    plot(t_scope1,v_c)
    % plot(t_scope1,-v_dac*43)
xlim([0.18, 0.2])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{s}(t)$','$v_{c}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(2,1,2), box on, grid on, hold on
    plot(t_scope1,-v_dac)
xlim([0.18, 0.2])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{dac}(t)$','Interpreter','latex'), legend boxon % R2018b and later
%% Plot vc=vref regulation result with switch closed

% Plot vc(t)=vref(t) regulation of scopemimicry
load("PQpoint_20261124_155059_Mp0.4323_phim+0.0026_after_switchclosed.mat");
Vref = 12*sqrt(2);

figure(3), hold on
subplot(3,2,1), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,3), box on, grid on, hold on   
    plot(t_sm,Vref-sm_E_d)
    plot(t_sm,-sm_E_q)
    plot(t_sm,Vref.*ones(length(t_sm),1), '--k') 
    plot(t_sm,zeros(length(t_sm),1),'--k')
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$V_{d}$','$V_{q}$','$V_{ref,d}$','$V_{ref,q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,5), box on, grid on, hold on
    plot(t_sm,sm_E_d)
    plot(t_sm,sm_E_q)
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Error [V]','Interpreter','latex')
legend('$E_{d}$','$E_{q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,2), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,4), box on, grid on, hold on   
    plot(t_sm,Vref-sm_E_d)
    plot(t_sm,-sm_E_q)
    plot(t_sm,Vref.*ones(length(t_sm),1), '--k') 
    plot(t_sm,zeros(length(t_sm),1),'--k')
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$V_{d}$','$V_{q}$','$V_{ref,d}$','$V_{ref,q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,6), box on, grid on, hold on
    plot(t_sm,sm_E_d)
    plot(t_sm,sm_E_q)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Error [V]','Interpreter','latex')
legend('$E_{d}$','$E_{q}$','Interpreter','latex'), legend boxon % R2018b and later

figure(4), hold on
subplot(2,1,1), box on, grid on, hold on
    plot(t_scope1,v_s)
    plot(t_scope1,v_c)
    % plot(t_scope1,-v_dac*43)
xlim([0.18, 0.2])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{s}(t)$','$v_{c}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(2,1,2), box on, grid on, hold on
    plot(t_scope1,-v_dac)
xlim([0.18, 0.2])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{dac}(t)$','Interpreter','latex'), legend boxon % R2018b and later

%% Plot vc=vref regulation result with a power point

% Plot vc(t)=vref(t) regulation of scopemimicry
load("PQpoint_20261124_155334_Mp0.5123_phim+0.0026_JacobianM.mat");

figure(5), hold on
subplot(3,2,1), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,3), box on, grid on, hold on   
    plot(t_sm,Vref-sm_E_d)
    plot(t_sm,-sm_E_q)
    plot(t_sm,Vref.*ones(length(t_sm),1), '--k') 
    plot(t_sm,zeros(length(t_sm),1),'--k')
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$V_{d}$','$V_{q}$','$V_{ref,d}$','$V_{ref,q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,5), box on, grid on, hold on
    plot(t_sm,sm_E_d)
    plot(t_sm,sm_E_q)
xlim([0, 0.4])
% ylim([4, 9])
ylabel('Error [V]','Interpreter','latex')
legend('$E_{d}$','$E_{q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,2), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,4), box on, grid on, hold on   
    plot(t_sm,Vref-sm_E_d)
    plot(t_sm,-sm_E_q)
    plot(t_sm,Vref.*ones(length(t_sm),1), '--k') 
    plot(t_sm,zeros(length(t_sm),1),'--k')
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$V_{d}$','$V_{q}$','$V_{ref,d}$','$V_{ref,q}$','Interpreter','latex'), legend boxon % R2018b and later
subplot(3,2,6), box on, grid on, hold on
    plot(t_sm,sm_E_d)
    plot(t_sm,sm_E_q)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Error [V]','Interpreter','latex')
legend('$E_{d}$','$E_{q}$','Interpreter','latex'), legend boxon % R2018b and later

figure(6), hold on
subplot(2,1,1), box on, grid on, hold on
    plot(t_scope1,v_s)
    plot(t_scope1,v_c)
    % plot(t_scope1,-v_dac*43)
xlim([0.18, 0.2])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{s}(t)$','$v_{c}(t)$','Interpreter','latex'), legend boxon % R2018b and later
subplot(2,1,2), box on, grid on, hold on
    plot(t_scope1,-v_dac)
xlim([0.18, 0.2])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{dac}(t)$','Interpreter','latex'), legend boxon % R2018b and later


figure(7), box on, grid on, hold on
    plot(t_sm,sm_Vgrid)
    plot(t_sm,sm_sine)
xlim([0.38, 0.4])
% ylim([4, 9])
ylabel('Voltage [V]','Interpreter','latex')
legend('$v_{c}(t)$','$v_{ref}(t)$','Interpreter','latex'), legend boxon % R2018b and later
%% Export
addpath('C:\Users\ana\Documents\PhD\Presentations et livrables\Templates_Loic\figure_PP_QUEVAL_20231221\core') % Add figure_PP folder to the path

% %Following tutorial without modifications
figure_PP(1,'vc=vs=vref_swopen_scopemimicry.png','width',13.125,'height',9) % Export to .png
figure_PP(2,'vc=vs=vref_swopen_picoscope.png','width',13.125,'height',9) % Export to .png
figure_PP(3,'vc=vs=vref_swclose_scopemimicry.png','width',13.125,'height',9) % Export to .png
figure_PP(4,'vc=vs=vref_swclose_picoscope.png','width',13.125,'height',9) % Export to .png
figure_PP(5,'vc=vs=vref_swclose_power_scopemimicry.png','width',13.125,'height',9) % Export to .png
figure_PP(6,'vc=vs=vref_swclose_power_picoscope.png','width',13.125,'height',9) % Export to .png
figure_PP(7,'vc=vs=vref_swclose_power_scoperipple.png','width',13.125,'height',9) % Export to .png
