function h = fcn_plot_ilimit(Vs,Is,varargin)
%FCN_PLOT_ILIMIT traces the PQ border of an rms current limit.
%   An rms current Is at the grid voltage Vs (peak) gives an apparent power
%   S = Vs/sqrt(2)*Is, a circle centred at (P,Q) = (0,0), drawn in kW/kVar.
%   Optional extra arguments are passed to plot (default ':k', hidden from
%   the legend). Returns the line handle.

if isempty(varargin)
    varargin = {':k','LineWidth',1,'HandleVisibility','off'};
end

phi_s_loop = 0:2*pi/400:2*pi;
Ps = 1/2*Vs*Is*sqrt(2)*cos(phi_s_loop);
Qs = 1/2*Vs*Is*sqrt(2)*sin(phi_s_loop);

h = plot(Ps/1000,Qs/1000,varargin{:});

end
