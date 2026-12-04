load("PQpoint_20261202_155215_Mp0.5382_phim-0.0020_PQ search.mat");

figure(1), hold on
subplot(2,1,1), box on, hold on,
plot(t_scope1,v_c)
ylabel("Voltage (V)")
xlim([0.02,0.06])
subplot(2,1,2), box on, hold on,
plot(t_scope1,i_c_pos)
ylabel("Current (A)")
xlabel("Time (s)")
xlim([0.02,0.06])