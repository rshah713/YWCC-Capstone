<!---
  Appointment Details (shell) for doctors and patients, based on the
  "Appointment Details · Doctor" and "Appointment Details · Patient" wireframes.
  Opened from the calendar with ?appointment_id=123.
  Only shows what the database has; no extra styling yet.
--->
<!--- Not logged in? auth_wall sends the user to the sign-in page and stops here --->
<cfinclude template="../templates/auth_wall.cfm">

<cfset role = session.role>
<cfset isPatient = role EQ "patient">

<!--- Load the appointment only if the id is a whole number. The query also checks it belongs to this user. --->
<cfparam name="url.appointment_id" default="">
<cfif isValid("integer", url.appointment_id)>
    <cfset qAppt = new calendar_data().getAppointment(url.appointment_id, role, session.user_id)>
    <cfset found = qAppt.recordCount EQ 1>
<cfelse>
    <cfset found = false>
</cfif>

<!--- "Back to calendar" opens the calendar on the appointment's month --->
<cfset backLink = "calendar.cfm">
<cfif found>
    <cfset backLink = "calendar.cfm?month=" & application.formatUserDateTime(qAppt.start_dtz, "yyyy-MM")>
</cfif>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="../templates/sharedHTMLHead.cfm">
        <title>Appointment Details</title>
    </head>

    <body>
        <cfinclude template="../templates/navbar.cfm">

        <cfoutput>
            <!--- Breadcrumb and back link --->
            <p>Calendar / Telehealth / Appointment details</p>
            <a href="#backLink#">&larr; Back to calendar</a>

            <h1>Appointment Details</h1>

            <!--- Bad id, or the appointment isn't this user's --->
            <cfif NOT found>
                <p>We couldn't find this appointment.</p>
            <cfelse>
                <p><cfif isPatient>See the details of your upcoming visit.<cfelse>Review this appointment before your visit.</cfif></p>

                <!--- The appointment itself --->
                <div>
                    <h2>#encodeForHTML(qAppt.meeting_title)#</h2>
                    <p>Appointment ###qAppt.appointment_id#</p>
                    <p>Date<br>#application.formatUserDateTime(qAppt.start_dtz, "EEE, mmm d, yyyy")#</p>
                    <p>Time<br>#application.formatUserDateTime(qAppt.start_dtz, "h:nn tt")#&ndash;#application.formatUserDateTime(qAppt.end_dtz, "h:nn tt")#</p>
                    <p>
                        <cfif isPatient>Doctor<cfelse>Patient</cfif><br>
                        <cfif isPatient>Dr. </cfif>#encodeForHTML(qAppt.other_first_name & " " & qAppt.other_last_name)#
                    </p>
                    <p>Recording consent<br>#yesNoFormat(val(qAppt.has_patient_recording_consent))#</p>
                </div>

                <!--- Meeting summary, if one has been written yet --->
                <div>
                    <h2>Meeting summary</h2>
                    <cfif len(qAppt.meeting_summary)>
                        <p>#encodeForHTML(qAppt.meeting_summary)#</p>
                    <cfelse>
                        <p>Not available yet. A summary is added to this appointment after the meeting ends.</p>
                    </cfif>
                </div>

                <!--- The other person: doctors see the patient's info, patients see their doctor --->
                <div>
                    <cfif isPatient>
                        <h2>Your doctor</h2>
                        <p>Name<br>Dr. #encodeForHTML(qAppt.other_first_name & " " & qAppt.other_last_name)#</p>
                        <p>Email<br>#encodeForHTML(qAppt.other_email)#</p>
                    <cfelse>
                        <h2>Patient</h2>
                        <p>User ###qAppt.other_user_id#</p>
                        <p>Name<br>#encodeForHTML(qAppt.other_first_name & " " & qAppt.other_last_name)#</p>
                        <p>Date of birth<br>#dateFormat(qAppt.other_date_of_birth, "mmm d, yyyy")#</p>
                        <p>Email<br>#encodeForHTML(qAppt.other_email)#</p>
                        <p>Gender<br>#encodeForHTML(qAppt.other_gender)#</p>
                    </cfif>
                </div>

                <!--- Meeting room name from the appointment --->
                <div>
                    <h2>Telehealth visit</h2>
                    <p>Meeting room<br>#encodeForHTML(qAppt.jitsi_room_name)#</p>
                </div>
            </cfif>
        </cfoutput>
    </body>
</html>
