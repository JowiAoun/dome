package studies;

import com.motivewave.platform.sdk.common.DataContext;
import com.motivewave.platform.sdk.common.Defaults;
import com.motivewave.platform.sdk.common.Enums;
import com.motivewave.platform.sdk.common.Inputs;
import com.motivewave.platform.sdk.common.desc.IntegerDescriptor;
import com.motivewave.platform.sdk.common.desc.PathDescriptor;
import com.motivewave.platform.sdk.common.desc.ValueDescriptor;
import com.motivewave.platform.sdk.study.Study;
import com.motivewave.platform.sdk.study.StudyHeader;

/**
 * A starting point: the highest high and lowest low of the last N bars, and
 * the line halfway between them. Rename it, change calculate(), and run
 * `mw-studies build` to see it in MotiveWave.
 */
@StudyHeader(
  namespace = "local.studies",          // your own namespace, so ids never clash with MotiveWave's
  id = "PRICE_CHANNEL",
  rb = "studies.nls.strings",           // the menu and dialog text, in nls/strings.properties
  name = "NAME_PRICE_CHANNEL",
  label = "LBL_PRICE_CHANNEL",
  desc = "DESC_PRICE_CHANNEL",
  menu = "MENU_MY_STUDIES",
  overlay = true,                       // draws on the price chart, not in its own pane
  studyOverlay = true)
public class PriceChannel extends Study
{
  enum Values { TOP, MID, BOTTOM }

  final static String TOP_PATH = "topPath", MID_PATH = "midPath", BOTTOM_PATH = "bottomPath";

  /** The settings dialog, and what the study draws and exports. */
  @Override
  public void initialize(Defaults defaults)
  {
    var sd = createSD();
    var tab = sd.addTab(get("TAB_GENERAL"));

    var inputs = tab.addGroup(get("GROUP_INPUTS"));
    inputs.addRow(new IntegerDescriptor(Inputs.PERIOD, get("LBL_PERIOD"), 20, 1, 9999, 1));

    var lines = tab.addGroup(get("GROUP_LINES"));
    lines.addRow(new PathDescriptor(TOP_PATH, get("LBL_TOP"), defaults.getGreen(), 1.0f, null, true, false, true));
    lines.addRow(new PathDescriptor(MID_PATH, get("LBL_MID"), defaults.getLineColor(), 1.0f, new float[] { 4f, 4f }, true, false, true));
    lines.addRow(new PathDescriptor(BOTTOM_PATH, get("LBL_BOTTOM"), defaults.getRed(), 1.0f, null, true, false, true));

    var rd = createRD();
    rd.setLabelSettings(Inputs.PERIOD);
    // Exported values show in the cursor data, and other studies and alerts can use them.
    rd.exportValue(new ValueDescriptor(Values.TOP, get("LBL_TOP"), new String[] { Inputs.PERIOD }));
    rd.exportValue(new ValueDescriptor(Values.MID, get("LBL_MID"), new String[] { Inputs.PERIOD }));
    rd.exportValue(new ValueDescriptor(Values.BOTTOM, get("LBL_BOTTOM"), new String[] { Inputs.PERIOD }));
    rd.declarePath(Values.TOP, TOP_PATH);
    rd.declarePath(Values.MID, MID_PATH);
    rd.declarePath(Values.BOTTOM, BOTTOM_PATH);
  }

  @Override
  public int getMinBars()
  {
    return getSettings().getInteger(Inputs.PERIOD) * 2;
  }

  /** Runs once per bar, oldest first, and again on each update of the last bar. */
  @Override
  protected void calculate(int index, DataContext ctx)
  {
    int period = getSettings().getInteger(Inputs.PERIOD);
    if (index < period) return;

    var series = ctx.getDataSeries();
    Double top = series.highest(index, period, Enums.BarInput.HIGH);
    Double bottom = series.lowest(index, period, Enums.BarInput.LOW);
    if (top == null || bottom == null) return;

    series.setDouble(index, Values.TOP, top);
    series.setDouble(index, Values.BOTTOM, bottom);
    series.setDouble(index, Values.MID, (top + bottom) / 2);
    series.setComplete(index);
  }
}
