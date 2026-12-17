import QtQuick 2.9
import QtQuick.LocalStorage 2.0
import org.asteroid.controls 1.0
import "WeatherApi.js" as Api

Application {
    id: app

    centerColor: "#153247"
    outerColor: "#050911"

    // Saved settings
    property string cityName: ""
    property real lat: 51.5074
    property real lon: -0.1278
    property bool useFahrenheit: false
    property bool useKmh: false
    property bool hasLocation: false

    // Weather state
    property bool loading: false
    property string statusToast: ""
    property string offlineError: ""
    property string lastUpdated: ""

    property real curTempC: 0
    property real curFeelsC: 0
    property int curHumidity: 0
    property int curCode: 0
    property bool curIsDay: true
    property real curWindKmh: 0
    property real curWindDir: 0
    property real todayHighC: 0
    property real todayLowC: 0
    property int todayPrecipProb: 0
    property real todayUvMax: 0
    property string sunriseTime: "--:--"
    property string sunsetTime: "--:--"
    property bool hasData: false

    property var hourlyList: []
    property var dailyList: []
    property real weekMinC: 0
    property real weekMaxC: 20

    // City search results
    property var searchResults: []
    property bool searching: false

    function showToast(msg) {
        statusToast = msg
        toastTimer.restart()
    }

    function closeTopPage() {
        if (layerStack.currentLayer) {
            layerStack.pop(layerStack.currentLayer)
        }
    }

    function fmtTemp(c) {
        if (useFahrenheit) return Math.round(c * 9 / 5 + 32) + "°"
        return Math.round(c) + "°"
    }

    function fmtWind(kmh) {
        if (useKmh) return Math.round(kmh) + " km/h"
        return Math.round(kmh * 0.621371) + " mph"
    }

    // --- SQLite persistence ---
    function openDb() {
        return LocalStorage.openDatabaseSync("SimpleWeatherDB", "1.0", "SimpleWeather Settings", 100000)
    }

    function saveSetting(key, val) {
        try {
            var db = openDb()
            db.transaction(function(tx) {
                tx.executeSql("CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)")
                tx.executeSql("INSERT OR REPLACE INTO kv (k, v) VALUES (?, ?)", [key, String(val)])
            })
        } catch (e) {}
    }

    function loadSettings() {
        try {
            var db = openDb()
            db.transaction(function(tx) {
                tx.executeSql("CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)")
                var rs = tx.executeSql("SELECT k, v FROM kv")
                for (var i = 0; i < rs.rows.length; i++) {
                    var k = rs.rows.item(i).k
                    var v = rs.rows.item(i).v
                    if (k === "cityName") app.cityName = v
                    else if (k === "lat") app.lat = parseFloat(v)
                    else if (k === "lon") app.lon = parseFloat(v)
                    else if (k === "useFahrenheit") app.useFahrenheit = (v === "true")
                    else if (k === "useKmh") app.useKmh = (v === "true")
                    else if (k === "hasLocation") app.hasLocation = (v === "true")
                    else if (k === "cachedJson" && v.length > 10) {
                        try { app.applyWeatherData(JSON.parse(v), false) } catch (ce) {}
                    }
                }
            })
        } catch (e) {}
    }

    function setLocation(name, newLat, newLon) {
        cityName = name
        lat = newLat
        lon = newLon
        hasLocation = true
        saveSetting("cityName", name)
        saveSetting("lat", newLat)
        saveSetting("lon", newLon)
        saveSetting("hasLocation", "true")
        refreshWeather()
    }

    function autoLocate() {
        loading = true
        offlineError = ""
        showToast("Locating...")
        Api.autoLocateWifi(function(loc) {
            offlineError = ""
            showToast("Found: " + loc.name)
            setLocation(loc.name, loc.lat, loc.lon)
        }, function(err) {
            loading = false
            offlineError = err
            showToast(err)
        })
    }

    function refreshWeather() {
        if (!hasLocation) {
            autoLocate()
            return
        }
        loading = true
        offlineError = ""
        Api.fetchWeather(lat, lon, function(data) {
            loading = false
            offlineError = ""
            applyWeatherData(data, true)
            saveSetting("cachedJson", JSON.stringify(data))
        }, function(err) {
            loading = false
            offlineError = err
            showToast(err)
        })
    }

    function applyWeatherData(data, updateTimestamp) {
        if (!data || !data.current) return
        var c = data.current
        curTempC = c.temperature_2m || 0
        curFeelsC = c.apparent_temperature !== undefined ? c.apparent_temperature : curTempC
        curHumidity = c.relative_humidity_2m || 0
        curCode = c.weather_code || 0
        curIsDay = (c.is_day === 1)
        curWindKmh = c.wind_speed_10m || 0
        curWindDir = c.wind_direction_10m || 0

        if (data.daily && data.daily.time && data.daily.time.length > 0) {
            todayHighC = data.daily.temperature_2m_max[0] || 0
            todayLowC = data.daily.temperature_2m_min[0] || 0
            todayPrecipProb = data.daily.precipitation_probability_max[0] || 0
            todayUvMax = data.daily.uv_index_max[0] || 0
            var sr = data.daily.sunrise[0] || ""
            var ss = data.daily.sunset[0] || ""
            sunriseTime = sr.indexOf("T") >= 0 ? sr.split("T")[1].slice(0, 5) : "--:--"
            sunsetTime = ss.indexOf("T") >= 0 ? ss.split("T")[1].slice(0, 5) : "--:--"

            var dList = []
            var minAll = 999, maxAll = -999
            for (var i = 0; i < data.daily.time.length; i++) {
                var lo = data.daily.temperature_2m_min[i]
                var hi = data.daily.temperature_2m_max[i]
                if (lo < minAll) minAll = lo
                if (hi > maxAll) maxAll = hi
                dList.push({
                    day: Api.shortDayName(data.daily.time[i], i),
                    code: data.daily.weather_code[i] || 0,
                    precip: data.daily.precipitation_probability_max[i] || 0,
                    lowC: lo,
                    highC: hi
                })
            }
            weekMinC = minAll
            weekMaxC = (maxAll > minAll) ? maxAll : (minAll + 1)
            dailyList = dList
        }

        if (data.hourly && data.hourly.time) {
            var hList = []
            var curIso = c.time || ""
            var startIdx = 0
            for (var h = 0; h < data.hourly.time.length; h++) {
                if (data.hourly.time[h] >= curIso) {
                    startIdx = h
                    break
                }
            }
            var endIdx = Math.min(startIdx + 18, data.hourly.time.length)
            for (var j = startIdx; j < endIdx; j++) {
                var tStr = data.hourly.time[j]
                var hhmm = tStr.indexOf("T") >= 0 ? tStr.split("T")[1].slice(0, 5) : tStr
                hList.push({
                    time: hhmm,
                    tempC: data.hourly.temperature_2m[j] || 0,
                    precip: data.hourly.precipitation_probability[j] || 0,
                    code: data.hourly.weather_code[j] || 0,
                    isDay: data.hourly.is_day[j] === 1
                })
            }
            hourlyList = hList
        }

        if (updateTimestamp) {
            var now = new Date()
            var hh = ("0" + now.getHours()).slice(-2)
            var mm = ("0" + now.getMinutes()).slice(-2)
            lastUpdated = hh + ":" + mm
        }
        hasData = true
    }

    Timer {
        id: toastTimer
        interval: 3500
        onTriggered: app.statusToast = ""
    }

    Connections {
        target: Http
        onFinished: Api.handleResponse(reqId, ok, body, error)
    }

    Timer {
        id: startupTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (hasLocation) {
                refreshWeather()
            } else {
                autoLocate()
            }
        }
    }

    Component.onCompleted: {
        Api.setHttp(Http)
        loadSettings()
        startupTimer.start()
    }

    // Shared Midnight-Glass Background
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#153247" }
            GradientStop { position: 0.45; color: "#0B1624" }
            GradientStop { position: 1.0; color: "#050911" }
        }
    }
    Rectangle {
        width: parent.width * 0.9
        height: parent.height * 0.42
        radius: width / 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: -height * 0.45
        color: "#1E6091"
        opacity: 0.22
    }

    LayerStack {
        id: layerStack
        firstPage: mainPagerPage
    }

    // --- Main 5-Page Horizontal Swipeable View ---
    Component {
        id: mainPagerPage
        Item {
            ListView {
                id: pager
                anchors.fill: parent
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                model: 5

                delegate: Item {
                    width: pager.width
                    height: pager.height

                    Loader {
                        anchors.fill: parent
                        sourceComponent: {
                            if (index === 0) return currentView
                            if (index === 1) return hourlyView
                            if (index === 2) return dailyView
                            if (index === 3) return detailsView
                            return settingsView
                        }
                    }
                }
            }

            PageDot {
                dotNumber: 5
                currentIndex: pager.currentIndex
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Dims.l(3.5)
                anchors.horizontalCenter: parent.horizontalCenter
                height: Dims.l(3)
            }
        }
    }

    // --- Page 1: Current Weather ---
    Component {
        id: currentView
        Item {
            Column {
                anchors.centerIn: parent
                width: parent.width * 0.84
                spacing: Dims.h(1.8)

                // City & updated
                Column {
                    width: parent.width
                    spacing: Dims.h(0.3)
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        font.pixelSize: Dims.l(4.3)
                        font.bold: true
                        font.letterSpacing: 2.0
                        color: "#F1F5F9"
                        text: app.cityName.length > 0 ? app.cityName.toUpperCase() : (app.loading ? "LOCATING..." : "TAP SETTINGS")
                    }
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Dims.l(3.4)
                        font.bold: !app.loading && app.offlineError.length > 0
                        color: (!app.loading && app.offlineError.length > 0) ? "#FDE68A" : "#80FFFFFF"
                        text: app.loading
                            ? "Updating..."
                            : (app.offlineError.length > 0
                                ? (app.hasData ? ("Offline • Cached " + app.lastUpdated + " • Tap to retry") : "Offline • Tap to retry")
                                : (app.lastUpdated.length > 0 ? ("Updated " + app.lastUpdated) : "Tap to refresh"))
                    }
                }

                // Icon + Big Temperature
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Dims.w(3)

                    Image {
                        width: Dims.l(24)
                        height: Dims.l(24)
                        anchors.verticalCenter: parent.verticalCenter
                        source: Api.wmoSvg(app.curCode, app.curIsDay)
                        sourceSize: Qt.size(128, 128)
                        smooth: true
                        fillMode: Image.PreserveAspectFit
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        font.pixelSize: Dims.l(22)
                        font.weight: Font.Light
                        color: "#FFFFFF"
                        text: app.hasData ? app.fmtTemp(app.curTempC) : "--°"
                    }
                }

                // Condition + High / Low
                Column {
                    width: parent.width
                    spacing: Dims.h(0.5)
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.pixelSize: app.hasData ? Dims.l(5.0) : Dims.l(4.0)
                        font.weight: Font.Medium
                        color: (!app.hasData && app.offlineError.length > 0) ? "#FDE68A" : "#FFFFFF"
                        text: app.hasData
                            ? Api.wmoDescription(app.curCode)
                            : (app.offlineError.length > 0 ? app.offlineError : "Waiting for weather...")
                    }
                    Label {
                        visible: app.hasData
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Dims.l(4.2)
                        color: "#93C5FD"
                        text: "H: " + app.fmtTemp(app.todayHighC) + "  •  L: " + app.fmtTemp(app.todayLowC)
                    }
                }

                // Quick metric pills
                Row {
                    visible: app.hasData
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Dims.w(3)

                    Rectangle {
                        height: Dims.h(9.5)
                        width: rainLbl.implicitWidth + Dims.w(6)
                        radius: height / 2
                        color: "#14FFFFFF"
                        border.color: "#22FFFFFF"
                        border.width: 1
                        Label {
                            id: rainLbl
                            anchors.centerIn: parent
                            font.pixelSize: Dims.l(3.7)
                            color: "#E2E8F0"
                            text: "Rain " + app.todayPrecipProb + "%"
                        }
                    }

                    Rectangle {
                        height: Dims.h(9.5)
                        width: windLbl.implicitWidth + Dims.w(6)
                        radius: height / 2
                        color: "#14FFFFFF"
                        border.color: "#22FFFFFF"
                        border.width: 1
                        Label {
                            id: windLbl
                            anchors.centerIn: parent
                            font.pixelSize: Dims.l(3.7)
                            color: "#E2E8F0"
                            text: app.fmtWind(app.curWindKmh)
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: app.refreshWeather()
            }
        }
    }

    // --- Page 2: Hourly Forecast ---
    Component {
        id: hourlyView
        Item {
            Flickable {
                anchors.fill: parent
                contentWidth: width
                contentHeight: hrCol.height + Dims.h(18)
                clip: true

                Column {
                    id: hrCol
                    width: parent.width
                    topPadding: Dims.h(8)
                    spacing: Dims.h(1.6)

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Dims.l(4.2)
                        font.bold: true
                        font.letterSpacing: 3.0
                        color: "#F1F5F9"
                        text: "HOURLY"
                    }

                    Repeater {
                        model: app.hourlyList
                        delegate: Rectangle {
                            width: parent.width * 0.84
                            height: Dims.h(12.5)
                            radius: Dims.w(4.2)
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: index === 0 ? "#1CFFFFFF" : "#10FFFFFF"
                            border.color: index === 0 ? "#4838BDF8" : "#1EFFFFFF"
                            border.width: 1

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: Dims.w(4)
                                anchors.rightMargin: Dims.w(4)

                                Label {
                                    width: parent.width * 0.30
                                    anchors.verticalCenter: parent.verticalCenter
                                    font.pixelSize: Dims.l(4.3)
                                    font.bold: index === 0
                                    color: "#FFFFFF"
                                    text: modelData.time
                                }

                                Item {
                                    width: parent.width * 0.20
                                    height: parent.height
                                    Image {
                                        anchors.centerIn: parent
                                        width: Dims.l(10.5)
                                        height: Dims.l(10.5)
                                        source: Api.wmoSvg(modelData.code, modelData.isDay)
                                        sourceSize: Qt.size(64, 64)
                                        smooth: true
                                        fillMode: Image.PreserveAspectFit
                                    }
                                }

                                Label {
                                    width: parent.width * 0.24
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: Dims.l(3.8)
                                    color: "#60A5FA"
                                    text: modelData.precip + "%"
                                }

                                Label {
                                    width: parent.width * 0.26
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    font.pixelSize: Dims.l(4.8)
                                    font.bold: true
                                    color: "#FFFFFF"
                                    text: app.fmtTemp(modelData.tempC)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Page 3: 7-Day Forecast ---
    Component {
        id: dailyView
        Item {
            Flickable {
                anchors.fill: parent
                contentWidth: width
                contentHeight: dayCol.height + Dims.h(18)
                clip: true

                Column {
                    id: dayCol
                    width: parent.width
                    topPadding: Dims.h(8)
                    spacing: Dims.h(1.6)

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Dims.l(4.2)
                        font.bold: true
                        font.letterSpacing: 3.0
                        color: "#F1F5F9"
                        text: "7-DAY"
                    }

                    Repeater {
                        model: app.dailyList
                        delegate: Rectangle {
                            readonly property real span: Math.max(1, app.weekMaxC - app.weekMinC)
                            readonly property real leftFrac: (modelData.lowC - app.weekMinC) / span
                            readonly property real widthFrac: Math.max(0.15, (modelData.highC - modelData.lowC) / span)

                            width: parent.width * 0.86
                            height: Dims.h(13)
                            radius: Dims.w(4.2)
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: index === 0 ? "#1CFFFFFF" : "#10FFFFFF"
                            border.color: index === 0 ? "#4838BDF8" : "#1EFFFFFF"
                            border.width: 1

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: Dims.w(3.5)
                                anchors.rightMargin: Dims.w(3.5)

                                Label {
                                    width: parent.width * 0.24
                                    anchors.verticalCenter: parent.verticalCenter
                                    font.pixelSize: Dims.l(4.2)
                                    font.bold: index === 0
                                    color: "#FFFFFF"
                                    text: modelData.day
                                }

                                Item {
                                    width: parent.width * 0.16
                                    height: parent.height
                                    Image {
                                        anchors.centerIn: parent
                                        width: Dims.l(10.5)
                                        height: Dims.l(10.5)
                                        source: Api.wmoSvg(modelData.code, true)
                                        sourceSize: Qt.size(64, 64)
                                        smooth: true
                                        fillMode: Image.PreserveAspectFit
                                    }
                                }

                                Label {
                                    width: parent.width * 0.16
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    font.pixelSize: Dims.l(4.0)
                                    color: "#94A3B8"
                                    text: app.fmtTemp(modelData.lowC)
                                }

                                Item {
                                    width: parent.width * 0.26
                                    height: parent.height
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: Dims.w(1.5)
                                        anchors.rightMargin: Dims.w(1.5)
                                        height: Dims.h(1.8)
                                        radius: height / 2
                                        color: "#26FFFFFF"

                                        Rectangle {
                                            x: parent.width * leftFrac
                                            width: parent.width * widthFrac
                                            height: parent.height
                                            radius: height / 2
                                            color: "#38BDF8"
                                        }
                                    }
                                }

                                Label {
                                    width: parent.width * 0.18
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    font.pixelSize: Dims.l(4.4)
                                    font.bold: true
                                    color: "#FFFFFF"
                                    text: app.fmtTemp(modelData.highC)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Page 4: Details Grid ---
    Component {
        id: detailsView
        Item {
            Column {
                anchors.centerIn: parent
                width: parent.width * 0.80
                spacing: Dims.h(2.0)

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Dims.l(4.2)
                    font.bold: true
                    font.letterSpacing: 3.0
                    color: "#F1F5F9"
                    text: "DETAILS"
                }

                Grid {
                    width: parent.width
                    columns: 2
                    spacing: Dims.w(2.2)

                    Repeater {
                        model: [
                            { title: "Feels Like", val: app.hasData ? app.fmtTemp(app.curFeelsC) : "--" },
                            { title: "Humidity", val: app.hasData ? (app.curHumidity + "%") : "--" },
                            { title: "Wind", val: app.hasData ? (app.fmtWind(app.curWindKmh) + " " + Api.compassDir(app.curWindDir)) : "--" },
                            { title: "UV Index", val: app.hasData ? (Math.round(app.todayUvMax) + " (" + Api.uvLabel(app.todayUvMax) + ")") : "--" },
                            { title: "Sunrise", val: app.sunriseTime },
                            { title: "Sunset", val: app.sunsetTime }
                        ]
                        delegate: Rectangle {
                            width: (parent.width - Dims.w(2.2)) / 2
                            height: Dims.h(16.5)
                            radius: Dims.w(4.2)
                            color: "#12FFFFFF"
                            border.color: "#22FFFFFF"
                            border.width: 1

                            Column {
                                anchors.centerIn: parent
                                width: parent.width * 0.9
                                spacing: Dims.h(0.5)
                                Label {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: Dims.l(3.4)
                                    color: "#93C5FD"
                                    text: modelData.title
                                }
                                Label {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    font.pixelSize: Dims.l(4.4)
                                    font.bold: true
                                    color: "#FFFFFF"
                                    text: modelData.val
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Page 5: Location & Units ---
    Component {
        id: settingsView
        Item {
            Flickable {
                anchors.fill: parent
                contentWidth: width
                contentHeight: setCol.height + Dims.h(18)
                clip: true

                Column {
                    id: setCol
                    width: parent.width
                    topPadding: Dims.h(8)
                    spacing: Dims.h(2.0)

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Dims.l(4.2)
                        font.bold: true
                        font.letterSpacing: 3.0
                        color: "#F1F5F9"
                        text: "SETTINGS"
                    }

                    // Auto-Locate via Wi-Fi
                    Rectangle {
                        width: parent.width * 0.78
                        height: Dims.h(12.5)
                        radius: height / 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: autoArea.pressed ? "#2563EB" : "#18FFFFFF"
                        border.color: "#38BDF8"
                        border.width: 1
                        Label {
                            anchors.centerIn: parent
                            font.pixelSize: Dims.l(4.1)
                            font.bold: true
                            color: "#E0F2FE"
                            text: "Auto-Locate"
                        }
                        MouseArea {
                            id: autoArea
                            anchors.fill: parent
                            onClicked: app.autoLocate()
                        }
                    }

                    // Search City
                    Rectangle {
                        width: parent.width * 0.78
                        height: Dims.h(12.5)
                        radius: height / 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: searchArea.pressed ? "#22FFFFFF" : "#12FFFFFF"
                        border.color: "#22FFFFFF"
                        border.width: 1
                        Label {
                            anchors.centerIn: parent
                            font.pixelSize: Dims.l(4.1)
                            color: "#FFFFFF"
                            text: "Search City..."
                        }
                        MouseArea {
                            id: searchArea
                            anchors.fill: parent
                            onClicked: layerStack.push(cityKeyboardPage)
                        }
                    }

                    // Temperature Unit Toggle
                    Rectangle {
                        width: parent.width * 0.78
                        height: Dims.h(12)
                        radius: height / 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: "#10FFFFFF"
                        border.color: "#22FFFFFF"
                        border.width: 1
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Dims.w(5)
                            anchors.rightMargin: Dims.w(5)
                            Label {
                                width: parent.width * 0.7
                                anchors.verticalCenter: parent.verticalCenter
                                font.pixelSize: Dims.l(4.3)
                                color: "#FFFFFF"
                                text: "Temperature"
                            }
                            Label {
                                width: parent.width * 0.3
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: Dims.l(4.5)
                                font.bold: true
                                color: "#93C5FD"
                                text: app.useFahrenheit ? "°F" : "°C"
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                app.useFahrenheit = !app.useFahrenheit
                                app.saveSetting("useFahrenheit", app.useFahrenheit)
                            }
                        }
                    }

                    // Wind Unit Toggle
                    Rectangle {
                        width: parent.width * 0.78
                        height: Dims.h(12)
                        radius: height / 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: "#10FFFFFF"
                        border.color: "#22FFFFFF"
                        border.width: 1
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Dims.w(5)
                            anchors.rightMargin: Dims.w(5)
                            Label {
                                width: parent.width * 0.65
                                anchors.verticalCenter: parent.verticalCenter
                                font.pixelSize: Dims.l(4.3)
                                color: "#FFFFFF"
                                text: "Wind Speed"
                            }
                            Label {
                                width: parent.width * 0.35
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: Dims.l(4.4)
                                font.bold: true
                                color: "#93C5FD"
                                text: app.useKmh ? "km/h" : "mph"
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                app.useKmh = !app.useKmh
                                app.saveSetting("useKmh", app.useKmh)
                            }
                        }
                    }
                }
            }
        }
    }

    // --- City Search Keyboard Page ---
    Component {
        id: cityKeyboardPage
        Item {
            WatchKeyboard {
                anchors.fill: parent
                appName: "SimpleWeather"
                title: "Search City"
                hintText: "Enter a city name to search"
                placeholder: "City name"
                passwordMode: false
                onAccepted: {
                    var q = value.trim()
                    if (q.length < 2) {
                        app.showToast("Enter 2+ letters")
                        return
                    }
                    app.searching = true
                    app.searchResults = []
                    app.closeTopPage()
                    layerStack.push(cityResultsPage)
                    Api.searchCity(q, function(list) {
                        app.searching = false
                        app.searchResults = list
                    }, function(err) {
                        app.searching = false
                        app.showToast("Search error: " + err)
                    })
                }
                onCanceled: app.closeTopPage()
            }
        }
    }

    // --- City Search Results Page ---
    Component {
        id: cityResultsPage
        Item {
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#153247" }
                    GradientStop { position: 0.45; color: "#0B1624" }
                    GradientStop { position: 1.0; color: "#050911" }
                }
            }

            Flickable {
                anchors.fill: parent
                contentWidth: width
                contentHeight: resCol.height + Dims.h(18)
                clip: true

                Column {
                    id: resCol
                    width: parent.width
                    topPadding: Dims.h(8)
                    spacing: Dims.h(1.8)

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Dims.l(4.2)
                        font.bold: true
                        font.letterSpacing: 3.0
                        color: "#F1F5F9"
                        text: app.searching ? "SEARCHING..." : "SELECT CITY"
                    }

                    Label {
                        visible: !app.searching && app.searchResults.length === 0
                        width: parent.width * 0.8
                        anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: Dims.h(6)
                        font.pixelSize: Dims.l(4.4)
                        color: "#94A3B8"
                        text: "No matching cities found."
                    }

                    Repeater {
                        model: app.searchResults
                        delegate: Rectangle {
                            width: parent.width * 0.84
                            height: Dims.h(14)
                            radius: Dims.w(3.5)
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: pickArea.pressed ? "#2563EB" : "#18FFFFFF"
                            border.color: "#33FFFFFF"
                            border.width: 1

                            Label {
                                anchors.centerIn: parent
                                width: parent.width * 0.88
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                font.pixelSize: Dims.l(4.4)
                                color: "#FFFFFF"
                                text: modelData.displayName
                            }

                            MouseArea {
                                id: pickArea
                                anchors.fill: parent
                                onClicked: {
                                    app.setLocation(modelData.name, modelData.lat, modelData.lon)
                                    app.showToast("Set: " + modelData.name)
                                    app.closeTopPage()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Top Toast Notification Banner ---
    Rectangle {
        visible: app.statusToast.length > 0
        width: parent.width * 0.84
        height: toastLbl.implicitHeight + Dims.h(4)
        radius: Dims.w(4)
        anchors.top: parent.top
        anchors.topMargin: Dims.h(12)
        anchors.horizontalCenter: parent.horizontalCenter
        color: "#F00B1E30"
        border.color: "#60A5FA"
        border.width: 2
        z: 999

        Label {
            id: toastLbl
            anchors.centerIn: parent
            width: parent.width * 0.88
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: Dims.l(4.2)
            color: "#FFFFFF"
            text: app.statusToast
        }
    }
}
