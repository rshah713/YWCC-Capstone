<cfinclude template="templates/auth_wall.cfm" >
<!--- Send logged-in users to the calendar --->
<cfset location(url="calendar-view/calendar.cfm", addToken=false)>

<cfscript>
if (structKeyExists(session, "role")) {
    role = session.role;
}

</cfscript>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
    </head>

    <body>
        <cfoutput>
            <h1>Placeholder dash for #role# until we get the calendar page</h1>
        </cfoutput>
    </body>
</html>
