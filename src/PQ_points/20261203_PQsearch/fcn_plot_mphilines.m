function [] = fcn_plot_mphilines(Vs,Udc,f,Rf,Lf,phi,M)
%UNTITLED Summary of this function goes here
%   Detailed explanation goes here

omega = 2*pi*f;
Vm=M.*Udc;
V_s = Vs/sqrt(2);
V_m = Vm/sqrt(2);

Ps = (V_s*(Rf*V_m.*cos(phi) - Rf*V_s + Lf*V_m*omega.*sin(phi)))/(Lf^2*omega^2 + Rf^2);
Qs = -(V_s*(Lf*V_s*omega + Rf*V_m.*sin(phi) - Lf*V_m*omega.*cos(phi)))/(Lf^2*omega^2 + Rf^2);

plot(Ps,Qs,'.','Color','#898989','LineWidth',5)

end

