#!/bin/bash
source ~/.config/waybar/weather.conf
set -euo pipefail

# =======================
# HELPERS
# =======================
round() {
  awk '{printf "%.0f", $1}'
}

code_to_icon() {
  local day="${2:-1}"
  case "$1" in
    0) [[ $day == 1 ]] && echo $'\ue30d' || echo $'\ue32b' ;;
    1|2) [[ $day == 1 ]] && echo $'\ue302' || echo $'\ue37e' ;;
    3) echo $'\ue33d' ;;
    45|48) echo $'\ue313' ;;
    51|53|55|56|57) echo $'\ue31c' ;;
    61|63|65|66|67|80|81|82) echo $'\ue318' ;;
    71|73|75|77|85|86) echo $'\ue31a' ;;
    95|96|99) echo $'\ue31d' ;;
    *) echo $'\ue374' ;;
  esac
}

code_to_text() {
  case "$1" in
    0) echo "Ясно" ;;
    1|2) echo "Предимно ясно" ;;
    3) echo "Облачно" ;;
    45|48) echo "Мъгла" ;;
    51|53|55) echo "Ръмеж" ;;
    56|57) echo "Леденоващ ръмеж" ;;
    61|63|65) echo "Дъжд" ;;
    66|67) echo "Леденоващ дъжд" ;;
    71|73|75|77) echo "Сняг" ;;
    80|81|82) echo "Превалявания" ;;
    85|86) echo "Снежни превалявания" ;;
    95) echo "Гръмотевична буря" ;;
    96|99) echo "Буря с градушка" ;;
    *) echo "Неизвестно" ;;
  esac
}

# =======================
# WEATHER FETCH
# =======================
WEATHER_JSON=$(curl -s \
  "https://api.open-meteo.com/v1/forecast\
?latitude=$LATITUDE\
&longitude=$LONGITUDE\
&current_weather=true\
&hourly=temperature_2m,apparent_temperature,precipitation_probability,weathercode,windspeed_10m\
&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weathercode\
&timezone=auto"
)

# =======================
# CURRENT WEATHER
# =======================
TEMP=$(jq -r '.current_weather.temperature' <<<"$WEATHER_JSON" | round)
CODE=$(jq -r '.current_weather.weathercode' <<<"$WEATHER_JSON")
WIND=$(jq -r '.current_weather.windspeed' <<<"$WEATHER_JSON" | round)

IS_DAY=$(jq -r '.current_weather.is_day' <<<"$WEATHER_JSON")
ICON=$(code_to_icon "$CODE" "$IS_DAY")

# =======================
# DAILY FORECAST
# =======================
TODAY_MIN=$(jq -r '.daily.temperature_2m_min[0]' <<<"$WEATHER_JSON" | round)
TODAY_MAX=$(jq -r '.daily.temperature_2m_max[0]' <<<"$WEATHER_JSON" | round)
TODAY_CODE=$(jq -r '.daily.weathercode[0]' <<<"$WEATHER_JSON")
TODAY_RAIN=$(jq -r '.daily.precipitation_probability_max[0]' <<<"$WEATHER_JSON")

TOM_MIN=$(jq -r '.daily.temperature_2m_min[1]' <<<"$WEATHER_JSON" | round)
TOM_MAX=$(jq -r '.daily.temperature_2m_max[1]' <<<"$WEATHER_JSON" | round)
TOM_CODE=$(jq -r '.daily.weathercode[1]' <<<"$WEATHER_JSON")
TOM_RAIN=$(jq -r '.daily.precipitation_probability_max[1]' <<<"$WEATHER_JSON")

# =======================
# HOURLY FORECAST (aligned to NOW)
# =======================
NOW=$(date +"%Y-%m-%dT%H:00")

START_INDEX=$(jq -r --arg now "$NOW" '
  .hourly.time | index($now) // 0
' <<<"$WEATHER_JSON")

FEELS_LIKE=$(jq -r ".hourly.apparent_temperature[$START_INDEX]" <<<"$WEATHER_JSON" | round)

HOURLY_FMT=""
for ((i=START_INDEX; i<START_INDEX+HOURS_AHEAD; i++)); do
  TIME=$(jq -r ".hourly.time[$i]" <<<"$WEATHER_JSON" | cut -dT -f2)
  TEMP_H=$(jq -r ".hourly.temperature_2m[$i]" <<<"$WEATHER_JSON" | round)
  FEELS_H=$(jq -r ".hourly.apparent_temperature[$i]" <<<"$WEATHER_JSON" | round)
  WIND_H=$(jq -r ".hourly.windspeed_10m[$i]" <<<"$WEATHER_JSON" | round)
  RAIN_H=$(jq -r ".hourly.precipitation_probability[$i]" <<<"$WEATHER_JSON")
  CODE_H=$(jq -r ".hourly.weathercode[$i]" <<<"$WEATHER_JSON")

  HOURLY_FMT+="$TIME  ${TEMP_H}°C (≈${FEELS_H}°)  🌧 ${RAIN_H}%  🌬 ${WIND_H} km/h  $(code_to_text "$CODE_H")"$'\n'
done

# =======================
# METEOALARM
# =======================
ALERT_TITLE=$(curl -s \
  "https://feeds.meteoalarm.org/feeds/meteoalarm-legacy-atom-$COUNTRY" \
  | xmllint --xpath \
    "string(//*[local-name()='entry']//*[local-name()='areaDesc' and text()='$TOWN']/../*[local-name()='title'])" \
    - 2>/dev/null \
  | tr '\n' ' '
)

LEVEL=$(grep -oE 'Green|Yellow|Orange|Red' <<<"$ALERT_TITLE" || true)

if [[ -n "$LEVEL" ]]; then
  ALERT_ICON=$'\uf071'
  CLASS="alert-${LEVEL,,}"
else
  ALERT_ICON=""
  CLASS="ok"
fi

# =======================
# TOOLTIP (pango markup)
# =======================
esc() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }
HOURLY_ROWS=""
for ((i=START_INDEX; i<START_INDEX+HOURS_AHEAD; i++)); do
  H_TIME=$(jq -r ".hourly.time[$i]" <<<"$WEATHER_JSON" | cut -dT -f2)
  H_TEMP=$(jq -r ".hourly.temperature_2m[$i]" <<<"$WEATHER_JSON" | round)
  H_RAIN=$(jq -r ".hourly.precipitation_probability[$i]" <<<"$WEATHER_JSON")
  H_CODE=$(jq -r ".hourly.weathercode[$i]" <<<"$WEATHER_JSON")
  H_HOUR=$((10#${H_TIME%%:*})); H_DAY=0; ((H_HOUR >= 7 && H_HOUR < 19)) && H_DAY=1
  HOURLY_ROWS+=$(printf '<span color="#7f849c">%s</span>  %s  <b>%3s°</b>  <span color="#89b4fa">%3s%%</span>' \
    "$H_TIME" "$(code_to_icon "$H_CODE" "$H_DAY")" "$H_TEMP" "$H_RAIN")$'\n'
done

if [[ -n "$LEVEL" ]]; then
  ALERT_LINE="<span color=\"#f9e2af\">$ALERT_ICON  $(esc <<<"$ALERT_TITLE")</span>"
else
  ALERT_LINE="<span color=\"#a6e3a1\">Няма предупреждения</span>"
fi

TOOLTIP="<span size=\"large\"><b>$(esc <<<"$TOWN")</b></span>
<span size=\"xx-large\">$ICON</span>  <span size=\"x-large\"><b>$TEMP°C</b></span>  $(code_to_text "$CODE")
<span color=\"#7f849c\">усеща се $FEELS_LIKE°C  ·  вятър $WIND km/h</span>

<b>Днес</b>   $(code_to_icon "$TODAY_CODE" 1)  $TODAY_MIN° – $TODAY_MAX°   <span color=\"#89b4fa\">${TODAY_RAIN}%</span>
<b>Утре</b>   $(code_to_icon "$TOM_CODE" 1)  $TOM_MIN° – $TOM_MAX°   <span color=\"#89b4fa\">${TOM_RAIN}%</span>

<b>Следващи часове</b>
${HOURLY_ROWS}
$ALERT_LINE"

TOOLTIP_JSON=$(jq -Rs . <<<"$TOOLTIP")

# =======================
# WAYBAR OUTPUT
# =======================
printf '{"text":"%s  %s°C %s","tooltip":%s,"class":"%s"}\n' \
  "$ICON" "$TEMP" "$ALERT_ICON" "$TOOLTIP_JSON" "$CLASS"
