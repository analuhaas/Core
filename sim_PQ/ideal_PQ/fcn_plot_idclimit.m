function h = fcn_plot_idclimit(Vdc,Idc_max,varargin)
%FCN_PLOT_IDCLIMIT traces the PQ border of the DC current limit.
%   The DC current limit Idc_max at the DC voltage Vdc bounds the active
%   power to |P| <= Vdc*Idc_max (losses neglected): two vertical lines in kW.
%   Idc_max defaults to 8 A. Optional extra arguments are passed to plot
%   (default '--k', hidden from the legend). Returns the handle of the first
%   line.

if nargin < 2 || isempty(Idc_max)
    Idc_max = 8;
end
if isempty(varargin)
    varargin = {'--k','LineWidth',1,'HandleVisibility','off'};
end

Ps = Vdc*Idc_max;

h = plot([Ps/1000 Ps/1000],[-200000 200000]/1000,varargin{:});
plot(-[Ps/1000 Ps/1000],[-200000 200000]/1000,varargin{:},'HandleVisibility','off');

end
