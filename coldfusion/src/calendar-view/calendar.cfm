<!---
  Calendar (shell) for doctors and patients, based on the "Doctor Calendar View"
  and "Patient Calendar View" wireframes. The logged-in role decides which one shows:
  doctors see their appointments; patients see appointments and medication reminders.
  Only shows what the database has; no extra styling yet.
--->
<!--- Not logged in? auth_wall sends the user to the sign-in page and stops here --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Who is logged in. Sign-in saves the role (doctor or patient) and user id in the session. --->
<cfset role = session.role>
<cfset isPatient = role EQ "patient">
<cfset today = application.userToday()>

<!--- Which month to show: ?month=yyyy-mm, or this month --->
<cfparam name="url.month" default="">
<!--- Only accept a real month like 2026-11; anything else falls back to this month --->
<cfif reFind("^\d{4}-\d{2}$", url.month) AND val(right(url.month, 2)) GTE 1 AND val(right(url.month, 2)) LTE 12>
    <cfset monthStart = createDate(left(url.month, 4), right(url.month, 2), 1)>
<cfelse>
    <cfset monthStart = createDate(year(today), month(today), 1)>
</cfif>

<!--- The grid starts on the Sunday on or before the 1st and ends after the last full week --->
<!--- leadDays = how many days of last month show before the 1st (dayOfWeek: Sun=1 ... Sat=7, so Sun gives 0) --->
<cfset leadDays = dayOfWeek(monthStart) - 1>
<cfset gridStart = dateAdd("d", -leadDays, monthStart)>
<!--- Enough rows to fit the lead days plus every day of the month (daysInMonth handles leap years) --->
<cfset weeks = ceiling((leadDays + daysInMonth(monthStart)) / 7)>
<cfset gridEnd = dateAdd("d", weeks * 7, gridStart)>
<!--- Query the month grid from midnight in the viewer's time zone --->
<cfset upcomingEnd = dateAdd("d", 7, now())>
<cfset gridRangeStart = application.parseUserDate(dateFormat(gridStart, "yyyy-mm-dd"))>
<cfset gridRangeEnd = application.parseUserDate(dateFormat(gridEnd, "yyyy-mm-dd"))>

<!--- Load the person, their appointments, and (patients only) their reminders --->
<cfset data = new calendar_data()>
<cfset qPerson = data.getPerson(role, session.user_id)>
<!--- Start empty, so the page still works if the person is not found --->
<cfset monthItems = []>
<cfset upcomingItems = []>
<cfset upcomingAppointments = 0>
<cfset upcomingReminders = 0>

<!--- Turn appointment rows into calendar items. "Other" is the patient for a doctor, the doctor for a patient. --->
<cffunction name="appointmentItems" returntype="array">
    <cfargument name="q" type="query" required="true">
    <cfset var items = []>
    <cfloop query="arguments.q">
        <cfset arrayAppend(items, {
            type: "appointment",
            at: arguments.q.start_dtz,
            endAt: arguments.q.end_dtz,
            roomName: arguments.q.jitsi_room_name,
            link: "appointment_details.cfm?appointment_id=" & arguments.q.appointment_id,
            gridLabel: application.formatUserDateTime(arguments.q.start_dtz, "h:nn") & " " & (isPatient ? "Dr. " : "") & arguments.q.other_last_name,
            person: (isPatient ? "Dr. " : "Patient: ") & arguments.q.other_first_name & " " & arguments.q.other_last_name,
            title: arguments.q.meeting_title
        })>
    </cfloop>
    <cfreturn items>
</cffunction>

<!--- Turn reminder rows into calendar items --->
<cffunction name="reminderItems" returntype="array">
    <cfargument name="q" type="query" required="true">
    <cfset var items = []>
    <cfloop query="arguments.q">
        <cfset arrayAppend(items, {
            type: "reminder",
            at: arguments.q.reminder_dtz,
            link: "reminder_details.cfm?reminder_id=" & arguments.q.reminder_id,
            gridLabel: application.formatUserDateTime(arguments.q.reminder_dtz, "h:nn tt") & " " & arguments.q.name,
            medication: arguments.q.name & " " & chr(183) & " " & arguments.q.dosage_amount & " " & arguments.q.dosage_unit
        })>
    </cfloop>
    <cfreturn items>
</cffunction>

<!--- Only load data for a real doctor/patient. Month = whole grid; Upcoming = now to 7 days from now. --->
<cfif qPerson.recordCount>
    <cfset monthItems = appointmentItems(data.getAppointments(role, session.user_id, gridRangeStart, gridRangeEnd))>
    <cfset upcomingItems = appointmentItems(data.getAppointments(role, session.user_id, now(), upcomingEnd))>
    <cfset upcomingAppointments = arrayLen(upcomingItems)>
    <!--- Patients also get medication reminders, added to the same lists --->
    <cfif isPatient>
        <cfset monthItems.append(reminderItems(data.getReminders(session.user_id, gridRangeStart, gridRangeEnd)), true)>
        <cfset reminders = reminderItems(data.getReminders(session.user_id, now(), upcomingEnd))>
        <cfset upcomingReminders = arrayLen(reminders)>
        <cfset upcomingItems.append(reminders, true)>
    </cfif>
</cfif>

<!--- Put appointments and reminders in time order, then group the month's items by day for the grid --->
<cfset byTime = function(a, b) { return dateCompare(a.at, b.at); }>
<cfset arraySort(monthItems, byTime)>
<cfset arraySort(upcomingItems, byTime)>
<!--- byDay looks like { "2026-11-05": [item, item], ... } so each grid square can find its items --->
<cfset byDay = {}>
<cfloop array="#monthItems#" item="item">
    <cfset key = application.formatUserDateTime(item.at, "yyyy-MM-dd")>
    <cfif NOT structKeyExists(byDay, key)><cfset byDay[key] = []></cfif>
    <cfset arrayAppend(byDay[key], item)>
</cfloop>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="../templates/sharedHTMLHead.cfm">
        <title><cfif isPatient>My Calendar<cfelse>Doctor Calendar</cfif></title>
    </head>

    <body>
        <cfinclude template="../templates/navbar.cfm">

        <cfoutput>
        <div class="page">
            <!--- Page title --->
            <cfif isPatient>
                <h1>My Calendar</h1>
                <p>See your doctor appointments and medication reminders in one place.</p>
            <cfelse>
                <h1>Doctor Calendar</h1>
                <p>Track your scheduled patient appointments.</p>
                <cfif qPerson.recordCount>
                    <p>Showing appointments for Dr. #encodeForHTML(qPerson.first_name & " " & qPerson.last_name)#</p>
                </cfif>
            </cfif>

            <!--- Logged in, but no matching row in the doctor or patient table --->
            <cfif qPerson.recordCount EQ 0>
                <p>We couldn't find your #role# account.</p>
            </cfif>

            <!--- Month name and previous / today / next buttons --->
            <div class="month-bar">
                <h2>#monthAsString(month(monthStart))# #year(monthStart)#</h2>
                <p class="month-nav">
                    <a href="?month=#dateFormat(dateAdd('m', -1, monthStart), 'yyyy-mm')#">&lsaquo;</a>
                    <!--- No month in the link, so it goes back to this month --->
                    <a href="?">Today</a>
                    <a href="?month=#dateFormat(dateAdd('m', 1, monthStart), 'yyyy-mm')#">&rsaquo;</a>
                </p>
            </div>

            <!--- Month grid, Sunday to Saturday. Each item links to its details page. --->
            <table class="cal">
                <tr>
                    <cfloop list="Sun,Mon,Tue,Wed,Thu,Fri,Sat" item="dayName"><th>#dayName#</th></cfloop>
                </tr>
                <cfloop from="0" to="#weeks - 1#" index="w">
                    <tr>
                        <cfloop from="0" to="6" index="d">
                            <!--- The date in this square: week number times 7, plus the day of the week --->
                            <cfset cellDate = dateAdd("d", w * 7 + d, gridStart)>
                            <cfset key = dateFormat(cellDate, "yyyy-mm-dd")>
                            <td class="cal-day<cfif month(cellDate) NEQ month(monthStart)> is-outside</cfif><cfif dateCompare(cellDate, today, "d") EQ 0> is-today</cfif>">
                                <!--- Day number, bold if it is today, then any appointments/reminders that day --->
                                <div class="cal-num"><cfif dateCompare(cellDate, today, "d") EQ 0><strong>#day(cellDate)#</strong><cfelse>#day(cellDate)#</cfif></div>
                                <cfif structKeyExists(byDay, key)>
                                    <cfloop array="#byDay[key]#" item="item">
                                        <a class="cal-event<cfif item.type EQ "reminder"> is-reminder</cfif>" href="#item.link#">#encodeForHTML(item.gridLabel)#</a>
                                    </cfloop>
                                </cfif>
                            </td>
                        </cfloop>
                    </tr>
                </cfloop>
            </table>

            <!--- Upcoming items for the next 7 days --->
            <cfif isPatient>
                <h2>Upcoming</h2>
                <p class="muted">#upcomingAppointments# appointment<cfif upcomingAppointments NEQ 1>s</cfif> &middot; #upcomingReminders# reminder<cfif upcomingReminders NEQ 1>s</cfif></p>
            <cfelse>
                <h2>Upcoming appointments</h2>
                <p class="muted">Next 7 days &middot; #upcomingAppointments# visit<cfif upcomingAppointments NEQ 1>s</cfif></p>
            </cfif>
            <cfif arrayIsEmpty(upcomingItems)>
                <p>Nothing in the next 7 days.</p>
            </cfif>

            <!--- Appointments show time range and person, reminders show the medication --->
            <cfif NOT arrayIsEmpty(upcomingItems)>
            <div class="upcoming-list">
                <cfloop array="#upcomingItems#" item="item">
                    <div class="upcoming-item">
                        <div>
                            <cfif item.type EQ "appointment">
                                <cfif isPatient><p class="upcoming-kind">Appointment</p></cfif>
                                <p class="upcoming-title">#application.formatUserDateTime(item.at, "EEE, mmm d, yyyy")#</p>
                                <p>#application.formatUserDateTime(item.at, "h:nn tt")#&ndash;#application.formatUserDateTime(item.endAt, "h:nn tt")#</p>
                                <p>#encodeForHTML(item.person)#</p>
                                <p>#encodeForHTML(item.title)#</p>
                            <cfelse>
                                <p class="upcoming-kind">Medication reminder</p>
                                <p class="upcoming-title">#application.formatUserDateTime(item.at, "EEE, mmm d")# &middot; #application.formatUserDateTime(item.at, "h:nn tt")#</p>
                                <p>#encodeForHTML(item.medication)#</p>
                            </cfif>
                        </div>
                        <div class="upcoming-actions">
                            <cfif item.type EQ "appointment">
                                <a class="button-link" href="../meeting.cfm?jitsi_room_name=#urlEncodedFormat(item.roomName)#">Join Meeting</a>
                            </cfif>
                            <a href="#item.link#">View Details</a>
                        </div>
                    </div>
                </cfloop>
            </div>
            </cfif>
        </div>
        </cfoutput>
    </body>
</html>
