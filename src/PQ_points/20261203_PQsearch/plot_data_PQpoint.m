folder = 'C:\Users\ana\Documents\PhD\Cartes_OnwTech\main_thingset\src\PQ_points\20261203_PQsearch';          % <-- change this
files  = dir(fullfile(folder, '*.mat'));

% figure(1), box on, hold on,
% for k = 1:numel(files)
%     filePath = fullfile(files(k).folder, files(k).name);
%     load(filePath);
% 
%     plot(Pfft,Qfft,'.k')
% 
%     ylabel("Q (VAr)")
%     xlabel("P (W)")
%     xlim([-60,60])
%     ylim([-60,60])
% end

load("PQpoint_20261204_144410_Mp0.5301_phim-0.1367_PQ search.mat")

figure(2), hold on
subplot(2,1,1), box on, hold on,
plot(t_scope1,v_c)
% plot(t_scope1,-v_dac.*43)
ylabel("Voltage (V)")
xlim([0.02,0.06])
subplot(2,1,2), box on, hold on,
plot(t_scope1,i_c_pos)
ylabel("Current (A)")
xlabel("Time (s)")
xlim([0.02,0.06])