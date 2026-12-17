.pragma library

function wmoDescription(code) {
    switch (code) {
    case 0: return "Clear Sky"
    case 1: return "Mainly Clear"
    case 2: return "Partly Cloudy"
    case 3: return "Overcast"
    case 45: case 48: return "Foggy"
    case 51: return "Light Drizzle"
    case 53: return "Drizzle"
    case 55: return "Heavy Drizzle"
    case 56: case 57: return "Freezing Drizzle"
    case 61: return "Light Rain"
    case 63: return "Rain"
    case 65: return "Heavy Rain"
    case 66: case 67: return "Freezing Rain"
    case 71: return "Light Snow"
    case 73: return "Snow"
    case 75: return "Heavy Snow"
    case 77: return "Snow Grains"
    case 80: return "Light Showers"
    case 81: return "Showers"
    case 82: return "Heavy Showers"
    case 85: case 86: return "Snow Showers"
    case 95: return "Thunderstorm"
    case 96: case 99: return "Storm & Hail"
    default: return "Unknown"
    }
}

function wmoSvg(code, isDay) {
    if (code === 0 || code === 1) return isDay ? "qrc:/icons/clear-day.png" : "qrc:/icons/clear-night.png"
    if (code === 2) return isDay ? "qrc:/icons/partly-cloudy-day.png" : "qrc:/icons/partly-cloudy-night.png"
    if (code === 3) return "qrc:/icons/cloudy.png"
    if (code === 45 || code === 48) return "qrc:/icons/fog.png"
    if (code >= 51 && code <= 55) return "qrc:/icons/drizzle.png"
    if (code === 56 || code === 57 || code === 66 || code === 67) return "qrc:/icons/sleet.png"
    if (code === 65 || code === 82) return "qrc:/icons/heavy-rain.png"
    if ((code >= 61 && code <= 64) || code === 80 || code === 81) return "qrc:/icons/rain.png"
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "qrc:/icons/snow.png"
    if (code === 95) return "qrc:/icons/thunderstorms.png"
    if (code >= 96) return "qrc:/icons/thunderstorms-rain.png"
    return "qrc:/icons/cloudy.png"
}

function wmoIcon(code, isDay) {
    if (code === 0 || code === 1) return isDay ? "ios-sunny" : "ios-moon"
    if (code === 2) return isDay ? "ios-partly-sunny" : "ios-cloudy-night"
    if (code === 3 || code === 45 || code === 48) return "ios-cloudy"
    if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "ios-rainy"
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "ios-snow"
    if (code >= 95) return "ios-thunderstorm"
    return "ios-cloudy"
}

function wmoColor(code, isDay) {
    if (code === 0 || code === 1) return isDay ? "#FBBF24" : "#93C5FD"
    if (code === 2) return isDay ? "#FCD34D" : "#93C5FD"
    if (code === 3 || code === 45 || code === 48) return "#CBD5E1"
    if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "#38BDF8"
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "#E0F2FE"
    if (code >= 95) return "#F59E0B"
    return "#CBD5E1"
}

function compassDir(deg) {
    var dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
    return dirs[Math.round(((deg % 360) / 45)) % 8]
}

function uvLabel(uv) {
    if (uv < 3) return "Low"
    if (uv < 6) return "Mod"
    if (uv < 8) return "High"
    if (uv < 11) return "V.High"
    return "Extreme"
}

function shortDayName(dateStr, idx) {
    if (idx === 0) return "Today"
    var parts = dateStr.split("-")
    if (parts.length !== 3) return dateStr
    var d = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10))
    var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    return days[d.getDay()]
}

var _http = null
var _pending = {}

function setHttp(h) {
    _http = h
}

function handleResponse(reqId, ok, body, err) {
    var cb = _pending[reqId]
    if (!cb) return
    delete _pending[reqId]
    if (ok) {
        try {
            cb.onSuccess(JSON.parse(body))
        } catch (e) {
            cb.onError("Invalid JSON response")
        }
    } else {
        cb.onError(err || "Network error")
    }
}

function httpGetJson(url, onSuccess, onError) {
    if (!_http) {
        onError("HTTP helper not ready")
        return
    }
    var reqId = _http.get(url)
    _pending[reqId] = { onSuccess: onSuccess, onError: onError }
}

function autoLocateWifi(onSuccess, onError) {
    httpGetJson("https://ipwho.is/", function(data) {
        if (data && data.success !== false && data.latitude !== undefined) {
            var label = data.city || "Current Location"
            if (data.country_code) label += ", " + data.country_code
            onSuccess({
                name: label,
                lat: data.latitude,
                lon: data.longitude
            })
        } else {
            // Fallback to ip-api.com
            httpGetJson("http://ip-api.com/json/?fields=status,city,countryCode,lat,lon", function(fb) {
                if (fb && fb.status === "success") {
                    var lbl = fb.city || "Current Location"
                    if (fb.countryCode) lbl += ", " + fb.countryCode
                    onSuccess({ name: lbl, lat: fb.lat, lon: fb.lon })
                } else {
                    onError("Could not detect location")
                }
            }, onError)
        }
    }, function() {
        httpGetJson("http://ip-api.com/json/?fields=status,city,countryCode,lat,lon", function(fb) {
            if (fb && fb.status === "success") {
                var lbl = fb.city || "Current Location"
                if (fb.countryCode) lbl += ", " + fb.countryCode
                onSuccess({ name: lbl, lat: fb.lat, lon: fb.lon })
            } else {
                onError("Wi-Fi location failed")
            }
        }, onError)
    })
}

function searchCity(query, onSuccess, onError) {
    var url = "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(query) + "&count=6&language=en&format=json"
    httpGetJson(url, function(data) {
        var list = []
        if (data && data.results) {
            for (var i = 0; i < data.results.length; i++) {
                var r = data.results[i]
                var label = r.name
                if (r.admin1 && r.admin1 !== r.name) label += ", " + r.admin1
                if (r.country_code) label += " (" + r.country_code + ")"
                list.push({
                    name: r.name + (r.country_code ? (", " + r.country_code) : ""),
                    displayName: label,
                    lat: r.latitude,
                    lon: r.longitude
                })
            }
        }
        onSuccess(list)
    }, onError)
}

function fetchWeather(lat, lon, onSuccess, onError) {
    var url = "https://api.open-meteo.com/v1/forecast"
        + "?latitude=" + lat
        + "&longitude=" + lon
        + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m,wind_direction_10m"
        + "&hourly=temperature_2m,precipitation_probability,weather_code,is_day"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max"
        + "&timezone=auto"
        + "&forecast_days=7"
    httpGetJson(url, onSuccess, onError)
}
