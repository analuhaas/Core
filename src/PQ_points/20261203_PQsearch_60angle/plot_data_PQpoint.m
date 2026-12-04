load("PQpoint_20261203_094507_Mp0.4907_phim-0.2369_PQ search.mat");

figure(1), hold on
subplot(2,1,1), box on, hold on,
plot(t_scope1,v_c)
plot(t_scope1,-v_dac.*43)
ylabel("Voltage (V)")
xlim([0.02,0.06])
subplot(2,1,2), box on, hold on,
plot(t_scope1,i_c_pos)
ylabel("Current (A)")
xlabel("Time (s)")
xlim([0.02,0.06])